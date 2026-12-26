package com.example.notification_keeper.service

import android.content.Context
import com.example.notification_keeper.app.R
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.widget.NotificationWidgetProvider

/** The code that came last, for the Quick Settings tile and the code widget. */
object LastCode {
    /** Older than this, nobody is waiting to type it any more. */
    private const val FRESH_MS = 15 * 60_000L

    fun isLocked(context: Context): Boolean =
        context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE)
            .getBoolean(NotificationWidgetProvider.PREF_VAULT_ON, false)

    /** Null with the vault on: then a code is behind the PIN like all the rest. */
    suspend fun get(context: Context, now: Long = System.currentTimeMillis()): NotificationEntity? =
        if (isLocked(context)) null
        else AppDatabase.getDatabase(context.applicationContext).notificationDao()
            .getLastCode(now - FRESH_MS, HiddenApps.of(context))

    /** Copies it out of sight. False when there is none. */
    suspend fun copy(context: Context): Boolean {
        val code = get(context)?.extractedCode ?: return false
        return SensitiveClipboard.copy(context, context.getString(R.string.alert_code_title), code)
    }
}
