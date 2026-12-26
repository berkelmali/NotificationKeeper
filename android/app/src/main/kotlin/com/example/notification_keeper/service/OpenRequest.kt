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
    private const val EXTRA_PLACE = "open_place"

    // The places in the app that something outside it leads to.
    // Others are named in res/xml/shortcuts.xml.
    const val DIGEST = "digest"
    const val BACKUP = "backup"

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

    /** The tap that opens one of the places above. */
    fun placeIntent(context: Context, place: String): PendingIntent = PendingIntent.getActivity(
        context, place.hashCode(),
        Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_PLACE, place)
        },
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    /** The place [intent] asks for, once. */
    fun takePlace(intent: Intent?): String? {
        val place = intent?.getStringExtra(EXTRA_PLACE) ?: return null
        intent.removeExtra(EXTRA_PLACE)
        return place.takeIf { intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0 }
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
