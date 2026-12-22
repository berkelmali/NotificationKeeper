package com.example.notification_keeper.service

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import com.example.notification_keeper.app.MainActivity

/**
 * Opens the app at one notification: what an alert or a widget row is about,
 * rather than the top of the archive.
 */
object OpenRequest {
    private const val EXTRA_ID = "open_notification_id"

    /**
     * The tap that opens [id], or just the app without one. [requestCode] tells
     * one tap from another: Android looks past the extras, and would lead every
     * alert to wherever the last one did.
     */
    fun pendingIntent(context: Context, requestCode: Int, id: Long?): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            id?.let { putExtra(EXTRA_ID, it) }
        }
        return PendingIntent.getActivity(
            context, requestCode, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    /**
     * The notification [intent] asks for, once: the app switcher starts the app
     * with the same intent again, long after the alert was dealt with.
     */
    fun take(intent: Intent?): Long? {
        if (intent == null || !intent.hasExtra(EXTRA_ID)) return null
        val id = intent.getLongExtra(EXTRA_ID, 0)
        intent.removeExtra(EXTRA_ID)
        val fromHistory = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        return id.takeIf { it > 0 && !fromHistory }
    }
}
