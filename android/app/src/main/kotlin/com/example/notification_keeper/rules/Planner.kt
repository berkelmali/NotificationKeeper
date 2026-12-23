package com.example.notification_keeper.rules

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.example.notification_keeper.app.R
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.service.HiddenApps
import com.example.notification_keeper.service.NotificationEvents
import com.example.notification_keeper.service.OpenRequest
import com.example.notification_keeper.widget.NotificationWidgetProvider
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import java.util.Calendar

/**
 * What has to happen at a certain time: digests and reminders. One alarm for
 * whatever is next, set again after each. An alarm needs no permission as long
 * as it may be a few minutes late, which these may.
 *
 * Alarms do not survive a restart of the phone, and some phones drop them along
 * with the app. So it is also set whenever the listener is bound, and what is
 * overdue is caught up on then, when the app opens, and every 15 minutes.
 */
object Planner {
    private const val TAG = "Planner"
    private const val PREFS = "notification_keeper_prefs"
    const val PREF_RULES = "rules"

    /** Minutes of the day, comma-separated. */
    const val PREF_DIGEST_TIMES = "digest_times"
    private const val PREF_DIGEST_LAST = "digest_last_at"
    const val DEFAULT_DIGEST_TIMES = "780,1200"

    private const val REMINDER_CHANNEL = "reminders"
    private const val DIGEST_CHANNEL = "digest"
    private val DIGEST_ID = "digest".hashCode()

    private val lock = Mutex()

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun rules(context: Context): List<Rule> = Rule.decode(prefs(context).getString(PREF_RULES, null))

    fun digestTimes(context: Context): List<Int> =
        prefs(context).getString(PREF_DIGEST_TIMES, DEFAULT_DIGEST_TIMES).orEmpty()
            .split(',').mapNotNull { it.trim().toIntOrNull() }.filter { it in 0 until 24 * 60 }.sorted()

    /** The first of [times] after [after], on the clock of the phone. */
    fun nextTime(times: List<Int>, after: Long): Long? {
        if (times.isEmpty()) return null
        for (day in 0..1) {
            for (minutes in times.sorted()) {
                val at = Calendar.getInstance().apply {
                    timeInMillis = after
                    add(Calendar.DAY_OF_YEAR, day)
                    set(Calendar.HOUR_OF_DAY, minutes / 60)
                    set(Calendar.MINUTE, minutes % 60)
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                }.timeInMillis
                if (at > after) return at
            }
        }
        return null
    }

    /** Does what is due, and sets the alarm for what is next. */
    suspend fun run(context: Context, now: Long = System.currentTimeMillis()) = lock.withLock {
        val app = context.applicationContext
        val dao = AppDatabase.getDatabase(app).notificationDao()
        try {
            // Nobody would see them while Android blocks this app's notifications:
            // what is due waits until it no longer does.
            if (!NotificationManagerCompat.from(app).areNotificationsEnabled()) return@withLock arm(app, now)
            val times = digestTimes(app)
            val last = prefs(app).getLong(PREF_DIGEST_LAST, 0)
            // The clock was set back, or this is the first time.
            if (last == 0L || last > now) prefs(app).edit().putLong(PREF_DIGEST_LAST, now).apply()
            else if ((nextTime(times, last) ?: Long.MAX_VALUE) <= now) {
                val held = dao.getHeld()
                if (held.isNotEmpty()) {
                    dao.closeDigest(now)
                    postDigest(app, held)
                    NotificationEvents.emit(NotificationEvents.UPDATED)
                }
                prefs(app).edit().putLong(PREF_DIGEST_LAST, now).apply()
            }
            for (row in dao.getDueReminders(now)) {
                postReminder(app, row)
                dao.setReminder(row.id, null)
                NotificationEvents.emit(NotificationEvents.UPDATED)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Not done", e)
        }
        arm(app, now)
    }

    private suspend fun arm(context: Context, now: Long) {
        val dao = AppDatabase.getDatabase(context).notificationDao()
        val digest = if (rules(context).any { it.on && it.action == Rule.Action.DIGEST } || dao.getHeld().isNotEmpty())
            nextTime(digestTimes(context), now) else null
        val next = listOfNotNull(digest, dao.getNextReminder(now)).minOrNull()
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return
        fun alarm(id: Int) = PendingIntent.getBroadcast(
            context, id, Intent(context, PlanReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        if (next == null) {
            alarms.cancel(alarm(0))
            alarms.cancel(alarm(1))
            return
        }
        // Without the exact-alarm permission there are two kinds: one that comes
        // within ten minutes, but not while the phone sleeps deeply, and one that
        // comes then too, but up to an hour late. The first one there does it.
        val at = maxOf(next, now + 1_000)
        alarms.setWindow(AlarmManager.RTC_WAKEUP, at, 10 * 60_000L, alarm(0))
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, alarm(1))
    }

    // --- What they look like ---

    private fun postDigest(context: Context, held: List<NotificationEntity>) {
        val vaultOn = prefs(context).getBoolean(NotificationWidgetProvider.PREF_VAULT_ON, false)
        val title = context.resources.getQuantityString(R.plurals.digest_title, held.size, held.size)
        val builder = builder(context, DIGEST_CHANNEL)
            .setContentTitle(title)
            .setContentText(context.getString(R.string.digest_body))
            .setContentIntent(OpenRequest.placeIntent(context, OpenRequest.DIGEST))
        if (!vaultOn) {
            // A hidden app's count, but what they said is not here: as with alerts.
            val hidden = HiddenApps.of(context)
            val lines = NotificationCompat.InboxStyle()
            for (row in held.filter { it.packageName !in hidden }.takeLast(6)) lines.addLine(listOfNotNull(row.title, row.content).joinToString(": "))
            builder.setStyle(lines)
        }
        post(context, DIGEST_ID, builder.build())
    }

    private fun postReminder(context: Context, row: NotificationEntity) {
        val quiet = HiddenApps.isQuiet(context, row.packageName)
        val id = "reminder_${row.id}".hashCode()
        val later = PendingIntent.getBroadcast(
            context, id,
            Intent(context, PlanReceiver::class.java).setAction(PlanReceiver.LATER).putExtra(PlanReceiver.ROW, row.id),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val title = row.title?.takeIf { it.isNotBlank() }
        post(
            context, id,
            builder(context, REMINDER_CHANNEL)
                .setContentTitle(if (quiet || title == null) context.getString(R.string.reminder_title) else title)
                .setContentText(if (quiet) context.getString(R.string.alert_locked_body) else row.content)
                .setSubText(if (quiet || title == null) null else context.getString(R.string.reminder_title))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setContentIntent(OpenRequest.pendingIntent(context, id, row.id))
                .addAction(0, context.getString(R.string.reminder_later), later)
                .build()
        )
    }

    private fun builder(context: Context, channel: String): NotificationCompat.Builder {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val reminder = channel == REMINDER_CHANNEL
            context.getSystemService(NotificationManager::class.java)?.createNotificationChannel(
                NotificationChannel(
                    channel,
                    context.getString(if (reminder) R.string.reminder_channel else R.string.digest_channel),
                    if (reminder) NotificationManager.IMPORTANCE_HIGH else NotificationManager.IMPORTANCE_DEFAULT
                )
            )
        }
        return NotificationCompat.Builder(context, channel).setSmallIcon(R.mipmap.ic_launcher).setAutoCancel(true)
    }

    private fun post(context: Context, id: Int, notification: Notification) {
        try {
            context.getSystemService(NotificationManager::class.java)?.notify(id, notification)
        } catch (e: SecurityException) {
            Log.w(TAG, "May not post: ${e.message}")
        }
    }
}

/** The alarm of [Planner], and the "in an hour" button of a reminder. */
class PlanReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        CoroutineScope(Dispatchers.IO).launch {
            try {
                if (intent.action == LATER) {
                    val row = intent.getLongExtra(ROW, 0)
                    AppDatabase.getDatabase(context.applicationContext).notificationDao()
                        .setReminder(row, System.currentTimeMillis() + 60 * 60_000L)
                    context.getSystemService(NotificationManager::class.java)?.cancel("reminder_$row".hashCode())
                    NotificationEvents.emit(NotificationEvents.UPDATED)
                }
                Planner.run(context)
            } finally {
                pending.finish()
            }
        }
    }

    companion object {
        const val LATER = "later"
        const val ROW = "row"
    }
}
