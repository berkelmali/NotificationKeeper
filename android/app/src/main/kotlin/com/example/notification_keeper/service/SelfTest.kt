package com.example.notification_keeper.service

import android.app.NotificationManager
import android.content.Context
import android.os.SystemClock
import android.service.notification.StatusBarNotification
import androidx.core.app.NotificationChannelCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.example.notification_keeper.app.R
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.withTimeoutOrNull

/**
 * "Does it work?", answered by trying: a notification of this app's own goes
 * all the way through Android and back to its listener. It is not kept, makes
 * no sound, and is taken away as soon as it has arrived.
 */
object SelfTest {
    private const val TAG = "self_test"
    private const val CHANNEL = "self_test"
    private const val PATIENCE_MS = 5_000L

    enum class Outcome { ARRIVED, LOST, NO_ACCESS, NOT_ALLOWED }

    /** @property tookMs how long it was on its way, if it arrived. */
    class Result(val outcome: Outcome, val tookMs: Long? = null)

    /** The one that is on its way, by its number. */
    @Volatile
    private var waiting: Pair<Int, CompletableDeferred<Unit>>? = null

    suspend fun run(context: Context, patienceMs: Long = PATIENCE_MS): Result {
        if (context.packageName !in NotificationManagerCompat.getEnabledListenerPackages(context)) return Result(Outcome.NO_ACCESS)
        val manager = NotificationManagerCompat.from(context)
        manager.createNotificationChannel(
            NotificationChannelCompat.Builder(CHANNEL, NotificationManagerCompat.IMPORTANCE_LOW)
                .setName(context.getString(R.string.self_test_channel)).setShowBadge(false).build()
        )
        val blocked = manager.getNotificationChannelCompat(CHANNEL)?.importance == NotificationManagerCompat.IMPORTANCE_NONE
        if (!manager.areNotificationsEnabled() || blocked) return Result(Outcome.NOT_ALLOWED)

        val started = SystemClock.elapsedRealtime()
        val id = started.toInt()
        val arrival = CompletableDeferred<Unit>()
        waiting = id to arrival
        val notification = NotificationCompat.Builder(context, CHANNEL)
            .setLogo(context)
            .setContentTitle(context.getString(R.string.self_test_title))
            .setContentText(context.getString(R.string.self_test_body))
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setTimeoutAfter(60_000)
            .build()
        val system = context.getSystemService(NotificationManager::class.java)
        return try {
            system.notify(TAG, id, notification)
            if (withTimeoutOrNull(patienceMs) { arrival.await() } == null) Result(Outcome.LOST)
            else Result(Outcome.ARRIVED, SystemClock.elapsedRealtime() - started)
        } catch (e: SecurityException) {
            Result(Outcome.NOT_ALLOWED)
        } finally {
            system.cancel(TAG, id)
            if (waiting?.first == id) waiting = null
        }
    }

    /** One of this app's own came by the listener. */
    fun passed(sbn: StatusBarNotification) {
        if (sbn.tag == TAG) waiting?.takeIf { it.first == sbn.id }?.second?.complete(Unit)
    }
}
