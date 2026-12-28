package com.example.notification_keeper.data.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import androidx.room.Transaction
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.data.entity.OutgoingEvent
import com.example.notification_keeper.data.entity.SeenEvent

@Dao
interface BridgeDao {
    // --- To the paired phone ---

    @Insert(onConflict = OnConflictStrategy.IGNORE)
    suspend fun enqueue(event: OutgoingEvent)

    /** In the order it happened, also within one millisecond: the ids are random, SQLite's own row number is not. */
    @Query("SELECT * FROM bridge_outbox ORDER BY createdAt, rowid LIMIT :limit")
    suspend fun waiting(limit: Int): List<OutgoingEvent>

    @Query("DELETE FROM bridge_outbox WHERE id = :id")
    suspend fun sent(id: String)

    /** What could not be sent for a day is no news any more. */
    @Query("DELETE FROM bridge_outbox WHERE createdAt < :before")
    suspend fun dropOlderThan(before: Long)

    @Query("DELETE FROM bridge_outbox")
    suspend fun clearOutbox()

    // --- From the paired phone ---

    @Insert(onConflict = OnConflictStrategy.IGNORE)
    suspend fun note(event: SeenEvent): Long

    @Insert
    suspend fun insert(notification: NotificationEntity): Long

    /** Keeps what event [id] brought, once. Null when it has been here before. */
    @Transaction
    suspend fun receive(id: String, notification: NotificationEntity, now: Long): Long? {
        requireNotNull(notification.sourceDevice) { "It has to say which phone it is from" }
        return if (note(SeenEvent(id, now)) == -1L) null else insert(notification)
    }

    @Query("DELETE FROM bridge_seen WHERE at < :before")
    suspend fun forgetSeenBefore(before: Long)
}
