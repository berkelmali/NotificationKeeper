package com.example.notification_keeper.data.entity

import androidx.room.Entity
import androidx.room.PrimaryKey

/** On its way to the paired phone, sealed already; waits here while there is no connection. */
@Entity(tableName = "bridge_outbox")
data class OutgoingEvent(
    @PrimaryKey val id: String,
    val body: String,
    val createdAt: Long,
)

/**
 * An event from the paired phone that was dealt with. One that comes a second time
 * is not kept again, not even when its notification has been deleted since.
 */
@Entity(tableName = "bridge_seen")
data class SeenEvent(
    @PrimaryKey val id: String,
    val at: Long,
)
