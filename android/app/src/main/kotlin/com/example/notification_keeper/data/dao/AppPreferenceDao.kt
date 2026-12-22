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
    
    @Query("SELECT isMonitored FROM app_preferences WHERE packageName = :packageName")
    suspend fun isMonitored(packageName: String): Boolean?

    @Query("DELETE FROM app_preferences WHERE packageName = :packageName")
    suspend fun delete(packageName: String)

    // New feature: per-app temporary snooze
    @Query("SELECT snoozedUntil FROM app_preferences WHERE packageName = :packageName")
    suspend fun getSnoozedUntil(packageName: String): Long?

    @Query("UPDATE app_preferences SET snoozedUntil = :until WHERE packageName = :packageName")
    suspend fun setSnoozedUntil(packageName: String, until: Long?)
}
