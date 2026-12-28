package com.example.notification_keeper.service

import android.content.Context
import java.util.Calendar

/** Feature 5: the hours in which everything is kept and nothing makes a sound. */
object QuietHours {
    fun isNow(context: Context): Boolean {
        val prefs = context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE)
        val enabled = prefs.getBoolean("quiet_hours_enabled", false)
        if (!enabled) return false

        val startHour = prefs.getInt("quiet_hours_start_hour", 22)
        val startMinute = prefs.getInt("quiet_hours_start_minute", 0)
        val endHour = prefs.getInt("quiet_hours_end_hour", 7)
        val endMinute = prefs.getInt("quiet_hours_end_minute", 0)

        val now = Calendar.getInstance()
        val currentMinutes = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
        val startMinutes = startHour * 60 + startMinute
        val endMinutes = endHour * 60 + endMinute

        return if (startMinutes <= endMinutes) {
            currentMinutes in startMinutes..endMinutes
        } else {
            currentMinutes >= startMinutes || currentMinutes <= endMinutes
        }
    }
}
