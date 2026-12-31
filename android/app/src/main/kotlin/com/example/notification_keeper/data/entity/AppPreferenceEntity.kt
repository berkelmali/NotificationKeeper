package com.example.notification_keeper.data.entity

import androidx.room.Entity
import androidx.room.PrimaryKey

@Entity(tableName = "app_preferences")
data class AppPreferenceEntity(
    @PrimaryKey val packageName: String,
    val isMonitored: Boolean,
    // New feature: temporary per-app snooze (epoch millis; null/past = not snoozed).
    // Distinct from the global Quiet Hours (base.apk) and the permanent isMonitored
    // toggle - lets the user pause just one noisy app for a few hours without
    // turning off monitoring for it entirely.
    val snoozedUntil: Long? = null,
    /** When that pause began; null for one from before this was noted. */
    val snoozedFrom: Long? = null,
    /** Of what it sends only the title is kept, who wrote and when (see TitleOnly). */
    val titleOnly: Boolean = false,
    /**
     * How many days what it sends is kept, 0 for as long as the archive is there.
     * Null goes by the setting for all apps.
     */
    val retentionDays: Int? = null,
) {
    /**
     * Whether nothing was to be saved of what the app posted at [time]. A pause
     * that begins after [now] is from before the phone's clock was set back: it
     * holds all the same.
     */
    fun isPausedAt(time: Long, now: Long): Boolean {
        val until = snoozedUntil ?: return false
        val from = snoozedFrom?.takeIf { it <= now } ?: Long.MIN_VALUE
        return time in from until until
    }
}
