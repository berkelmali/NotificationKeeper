package com.example.notification_keeper.data.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import androidx.room.Transaction
import com.example.notification_keeper.data.entity.AppPreferenceEntity

@Dao
interface AppPreferenceDao {
    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insert(preference: AppPreferenceEntity)

    // Switches keeping on or off and nothing else. A REPLACE of the whole row
    // here used to clear the app's snooze as a side effect.
    @Query("UPDATE app_preferences SET isMonitored = :isMonitored WHERE packageName = :packageName")
    suspend fun updateMonitored(packageName: String, isMonitored: Boolean): Int

    // One app, or every app on the phone, in one step. Only an app that was
    // never switched before gets a fresh row.
    @Transaction
    suspend fun setMonitored(packages: List<String>, isMonitored: Boolean) {
        for (name in packages) {
            if (updateMonitored(name, isMonitored) == 0) insert(AppPreferenceEntity(name, isMonitored))
        }
    }

    @Query("SELECT * FROM app_preferences")
    suspend fun getAll(): List<AppPreferenceEntity>
    
    @Query("SELECT * FROM app_preferences WHERE packageName = :packageName")
    suspend fun get(packageName: String): AppPreferenceEntity?

    @Query("DELETE FROM app_preferences WHERE packageName = :packageName")
    suspend fun delete(packageName: String)

    /** Saves nothing of one app from [now] until [until]. A pause that is still running goes on. */
    @Transaction
    suspend fun pause(packageName: String, now: Long, until: Long) {
        // Pausing an app does not switch it on.
        val app = get(packageName) ?: AppPreferenceEntity(packageName, isMonitored = false)
        val from = if (app.isPausedAt(now, now)) app.snoozedFrom else now
        insert(app.copy(snoozedFrom = from, snoozedUntil = until))
    }

    @Query("UPDATE app_preferences SET titleOnly = :on WHERE packageName = :packageName")
    suspend fun updateTitleOnly(packageName: String, on: Boolean): Int

    @Query("UPDATE app_preferences SET retentionDays = :days WHERE packageName = :packageName")
    suspend fun updateRetention(packageName: String, days: Int?): Int

    /** Neither of the two switches an app on. */
    @Transaction
    suspend fun setTitleOnly(packageName: String, on: Boolean) {
        if (updateTitleOnly(packageName, on) == 0) insert(AppPreferenceEntity(packageName, isMonitored = false, titleOnly = on))
    }

    @Transaction
    suspend fun setRetention(packageName: String, days: Int?) {
        if (updateRetention(packageName, days) == 0) insert(AppPreferenceEntity(packageName, isMonitored = false, retentionDays = days))
    }

    /** Ends a pause at [now]. What was posted during it still counts as paused. */
    @Query("UPDATE app_preferences SET snoozedUntil = :now WHERE packageName = :packageName AND snoozedUntil > :now")
    suspend fun resume(packageName: String, now: Long)
}
