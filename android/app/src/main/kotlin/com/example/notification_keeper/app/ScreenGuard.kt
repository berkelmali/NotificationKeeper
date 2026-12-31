package com.example.notification_keeper.app

import android.app.Activity
import android.content.Context
import android.os.Build
import android.view.WindowManager
import com.example.notification_keeper.widget.NotificationWidgetProvider

/**
 * Whether the screen of this app can be captured. The user can forbid it, vault
 * or not; before Android 13 the vault does as well, since hiding the app
 * switcher's thumbnail takes the same flag there.
 */
object ScreenGuard {
    const val PREF = "block_screenshots"

    private fun prefs(context: Context) = context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE)

    fun isOn(context: Context): Boolean = prefs(context).getBoolean(PREF, false)

    fun set(activity: Activity, on: Boolean) {
        prefs(activity).edit().putBoolean(PREF, on).apply()
        apply(activity)
    }

    fun apply(
        activity: Activity,
        vaultOn: Boolean = prefs(activity).getBoolean(NotificationWidgetProvider.PREF_VAULT_ON, false),
    ) {
        val secure = isOn(activity) || vaultOn && Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU
        activity.window.setFlags(if (secure) WindowManager.LayoutParams.FLAG_SECURE else 0, WindowManager.LayoutParams.FLAG_SECURE)
    }
}
