package com.example.notification_keeper.bridge

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.util.Log
import androidx.core.app.NotificationCompat
import com.example.notification_keeper.app.R
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.data.entity.SeenEvent
import com.example.notification_keeper.service.AlertChannel
import com.example.notification_keeper.service.CodeExtractor
import com.example.notification_keeper.service.CopyCodeReceiver
import com.example.notification_keeper.service.HiddenApps
import com.example.notification_keeper.service.InstantAlertPlan
import com.example.notification_keeper.service.NotificationEvents
import com.example.notification_keeper.service.OpenRequest
import com.example.notification_keeper.service.QuietHours
import com.example.notification_keeper.service.ShownAlerts.about
import com.example.notification_keeper.service.TitleOnly
import com.example.notification_keeper.widget.NotificationWidgetProvider

/**
 * What the other phone sent, on this one: a row of the archive and an alert.
 *
 * It goes no further. The row says which phone it is from, and such a row is
 * never sent (see [Forwarder]); the alert is this app's own, which the listener
 * leaves out. Two phones that send each other everything do not start a loop.
 */
class Arrival(private val context: Context, private val store: BridgeStore) {
    private val dao get() = AppDatabase.getDatabase(context).bridgeDao()
    private val device get() = store.peer?.name?.ifBlank { null } ?: context.getString(R.string.bridge_other_phone)

    suspend fun take(id: String, event: RemoteEvent) {
        val now = System.currentTimeMillis()
        store.heardAt = maxOf(store.heardAt, minOf(event.at, now))
        when (event) {
            is RemoteEvent.Note -> keep(id, now, row(event.app, event.title, event.text, event.at, now, event.who, event.category))
                ?.let { alert(it, event.label ?: event.app) }
            is RemoteEvent.Sms -> keep(id, now, row(event.app, event.from, event.text, event.at, now, event.from, NotificationCompat.CATEGORY_MESSAGE))
                ?.let { alert(it, null) }
            is RemoteEvent.Call -> call(id, event, now)
            is RemoteEvent.LowBattery -> if (dao.note(SeenEvent(id, now)) != -1L && now - event.at < BATTERY_NEWS_MS) {
                post(BATTERY_ID, builder().setContentTitle(context.getString(R.string.bridge_battery_title, device, event.percent))
                    .setContentText(context.getString(R.string.bridge_battery_body))
                    .setContentIntent(OpenRequest.pendingIntent(context, BATTERY_ID, null)))
            }
            // As a code would come, sound and all: that is what the owner wants to know.
            is RemoteEvent.Test -> if (dao.note(SeenEvent(id, now)) != -1L) {
                tell(TEST_ID, context.getString(R.string.bridge_test_title), context.getString(R.string.bridge_test_body, device), AlertChannel.BRIDGE_CODES)
            }
        }
    }

    /** Nothing is heard of the other phone: whoever relies on it had better know before a code is due. */
    fun silent() = tell(SILENT_ID, context.getString(R.string.bridge_silent_title, device), context.getString(R.string.bridge_silent_body))

    fun heardAgain() {
        manager?.cancel(SILENT_ID)
    }

    /** The pair is over, and not because the owner of this phone ended it here. */
    fun lost(peer: PhoneStatus?) {
        val name = peer?.name?.ifBlank { null } ?: context.getString(R.string.bridge_other_phone)
        manager?.cancel(SILENT_ID)
        tell(LOST_ID, context.getString(R.string.bridge_lost_title), context.getString(R.string.bridge_lost_body, name))
    }

    private fun tell(id: Int, title: String, body: String, channel: AlertChannel = AlertChannel.BRIDGE) = post(
        id, builder(channel).setContentTitle(title).setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body)).setContentIntent(OpenRequest.pendingIntent(context, id, null))
    )

    private fun row(app: String, title: String?, text: String?, at: Long, now: Long, who: String?, category: String?): NotificationEntity {
        val code = if (category == NotificationCompat.CATEGORY_CALL) null else CodeExtractor.extract(title, text)
        return NotificationEntity(
            packageName = app, title = title, content = text, subText = null,
            // The other phone's clock may be ahead; nothing is from tomorrow.
            timestamp = minOf(at, now),
            category = category, groupKey = null, isGroupSummary = false, messagingUser = who,
            isOtp = code != null, extractedCode = code, sourceDevice = device,
        )
    }

    /** Null when it was here before: then nothing alerts a second time either. */
    private suspend fun keep(id: String, now: Long, sent: NotificationEntity): NotificationEntity? {
        // Of a call there is nothing but who it was. Anything else goes by what the
        // user chose for the app, on whichever phone it came in.
        val titleOnly = sent.category != NotificationCompat.CATEGORY_CALL &&
            AppDatabase.getDatabase(context).appPreferenceDao().get(sent.packageName)?.titleOnly == true
        val row = if (titleOnly) TitleOnly.of(context, sent) else sent
        val rowId = dao.receive(id, row, now) ?: return null
        NotificationEvents.emit(NotificationEvents.POSTED, listOf(rowId))
        NotificationWidgetProvider.requestUpdate(context)
        return row.copy(id = rowId)
    }

    private suspend fun call(id: String, event: RemoteEvent.Call, now: Long) {
        val alertId = "bridge call ${event.at}".hashCode()
        val who = event.who ?: context.getString(R.string.bridge_unknown_caller)
        val quiet = HiddenApps.isQuiet(context, event.app)
        val shown = if (quiet) context.getString(R.string.alert_locked_body) else who
        if (event.state == RemoteEvent.Call.State.RINGING) {
            // Only while it rings, as far as anybody can tell. The other phone's clock may be ahead.
            val left = minOf(RINGING_MS - (now - event.at), RINGING_MS)
            if (dao.note(SeenEvent(id, now)) == -1L || left <= 0) return
            post(alertId, builder(AlertChannel.BRIDGE_CALLS).setContentTitle(context.getString(R.string.bridge_call_ringing)).setContentText(shown)
                .setCategory(NotificationCompat.CATEGORY_CALL).setTimeoutAfter(left)
                .setContentIntent(OpenRequest.pendingIntent(context, alertId, null)), again = !QuietHours.isNow(context))
            return
        }
        val missed = event.state == RemoteEvent.Call.State.MISSED
        val text = context.getString(if (missed) R.string.bridge_call_missed else R.string.bridge_call_answered)
        val row = row(event.app, who, text, event.at, now, who, NotificationCompat.CATEGORY_CALL).copy(isRead = !missed)
        val kept = keep(id, now, row) ?: return
        if (!missed) {
            manager?.cancel(alertId)
            return
        }
        post(alertId, builder().setContentTitle(text).setContentText(shown).setWhen(kept.timestamp)
            .setContentIntent(OpenRequest.pendingIntent(context, alertId, kept.id)))
    }

    private fun alert(row: NotificationEntity, label: String?) {
        val plan = InstantAlertPlan.capture(row.isOtp, row.title, row.extractedCode, HiddenApps.isQuiet(context, row.packageName))
        // A code has an alert of its own; of a chat, the newest message is enough.
        val alertId = (if (row.isOtp) "bridge ${row.id}" else "bridge ${row.packageName} ${row.title}").hashCode()
        val from = listOfNotNull(label, row.title?.takeIf { it != label }).joinToString(": ")
        val alert = builder(if (row.isOtp) AlertChannel.BRIDGE_CODES else AlertChannel.BRIDGE).setWhen(row.timestamp).about(row.id)
            .setContentIntent(OpenRequest.pendingIntent(context, alertId, row.id))
        when (val body = plan.body) {
            is InstantAlertPlan.Body.Locked -> alert.setContentTitle(context.getString(R.string.bridge_locked_title))
                .setContentText(context.getString(R.string.alert_locked_body))
            is InstantAlertPlan.Body.Code -> alert.setContentTitle(context.getString(R.string.bridge_code_title, body.code))
                .setContentText(from).setStyle(NotificationCompat.BigTextStyle().bigText("$from\n${row.content.orEmpty()}"))
            else -> alert.setContentTitle(from.ifEmpty { context.getString(R.string.bridge_locked_title) })
                .setContentText(row.content).setStyle(NotificationCompat.BigTextStyle().bigText(row.content))
        }
        plan.copyCode?.let { code ->
            val copy = Intent(context, CopyCodeReceiver::class.java)
                .putExtra(CopyCodeReceiver.EXTRA_CODE, code).putExtra(CopyCodeReceiver.EXTRA_NOTIFICATION_ID, alertId)
            alert.addAction(
                0, context.getString(R.string.alert_copy_code),
                PendingIntent.getBroadcast(context, alertId, copy, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            )
        }
        post(alertId, alert)
    }

    private fun builder(channel: AlertChannel = AlertChannel.BRIDGE) = channel.builder(context)
        .setSubText(device)
        .setShowWhen(true)
        .setAutoCancel(true)
        .setPriority(NotificationCompat.PRIORITY_HIGH)
        // In quiet hours it is there, and makes no sound.
        .setSilent(QuietHours.isNow(context))

    private val manager get() = context.getSystemService(NotificationManager::class.java)

    /** With [again] it sounds on and on, until it is seen to or the time is over. */
    private fun post(id: Int, alert: NotificationCompat.Builder, again: Boolean = false) {
        val notification = alert.build()
        if (again) notification.flags = notification.flags or Notification.FLAG_INSISTENT
        try {
            manager?.notify(id, notification)
        } catch (e: SecurityException) {
            // It is in the archive all the same.
            Log.w("Arrival", "Could not post an alert: ${e.message}")
        }
    }

    companion object {
        private val BATTERY_ID = "bridge battery".hashCode()
        private val TEST_ID = "bridge test".hashCode()
        private val SILENT_ID = "bridge silent".hashCode()
        private val LOST_ID = "bridge lost".hashCode()

        /** After this long a phone has stopped ringing. */
        private const val RINGING_MS = 60_000L
        private const val BATTERY_NEWS_MS = 6 * 60 * 60_000L
    }
}
