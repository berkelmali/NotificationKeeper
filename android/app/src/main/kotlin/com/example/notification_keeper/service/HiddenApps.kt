package com.example.notification_keeper.service

import android.content.Context
import com.example.notification_keeper.widget.NotificationWidgetProvider

/**
 * The apps the user keeps behind the vault's PIN. What they send is kept like
 * anything else, and shown nowhere until the PIN is entered for it.
 */
object HiddenApps {
    const val PREF = "hidden_apps"

    fun of(context: Context): Set<String> = prefs(context).getStringSet(PREF, null).orEmpty()

    /** Whether an alert says only that something came: with the vault on, or for one of these apps. */
    fun isQuiet(context: Context, packageName: String): Boolean =
        prefs(context).getBoolean(NotificationWidgetProvider.PREF_VAULT_ON, false) || packageName in of(context)

    fun set(context: Context, packages: Collection<String>) {
        prefs(context).edit().putStringSet(PREF, packages.toSet()).commit()
    }

    private fun prefs(context: Context) = context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE)
}
