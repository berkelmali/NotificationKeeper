package com.example.notification_keeper.service

import android.app.NotificationManager
import android.content.Context
import android.os.Bundle
import androidx.core.app.NotificationCompat

/** Which message of the archive an alert of this app's own is about, so that it can go when the message's code does. */
object ShownAlerts {
    private const val EXTRA_ROW = "notification_keeper.row"

    fun NotificationCompat.Builder.about(rowId: Long): NotificationCompat.Builder =
        addExtras(Bundle().apply { putLong(EXTRA_ROW, rowId) })

    /**
     * Clears the alerts and reminders about [rows]. An app has one alert at a
     * time: by now it may be about a newer message, and then it stays.
     */
    fun takeBack(context: Context, rows: Collection<Long>) {
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        for (shown in manager.activeNotifications.orEmpty()) {
            if (shown.notification.extras.getLong(EXTRA_ROW, -1) in rows) manager.cancel(shown.tag, shown.id)
        }
    }
}
