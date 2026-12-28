package com.example.notification_keeper.backup

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import com.example.notification_keeper.app.R
import com.example.notification_keeper.service.OpenRequest
import com.example.notification_keeper.service.setLogo

/** Says that the automatic backup did not work. Taps open the backup's settings. */
internal object BackupTrouble {
    private const val CHANNEL = "backup"

    fun tell(context: Context) {
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, context.getString(R.string.backup_channel), NotificationManager.IMPORTANCE_LOW)
            )
        }
        try {
            manager.notify(
                CHANNEL.hashCode(),
                NotificationCompat.Builder(context, CHANNEL)
                    .setLogo(context)
                    .setContentTitle(context.getString(R.string.backup_failed_title))
                    .setContentText(context.getString(R.string.backup_failed_body))
                    .setStyle(NotificationCompat.BigTextStyle().bigText(context.getString(R.string.backup_failed_body)))
                    .setContentIntent(OpenRequest.placeIntent(context, OpenRequest.BACKUP))
                    .setAutoCancel(true)
                    .build()
            )
        } catch (e: SecurityException) {
            Log.w("BackupTrouble", "May not post: ${e.message}")
        }
    }
}
