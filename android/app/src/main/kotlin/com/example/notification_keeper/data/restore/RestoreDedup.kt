package com.example.notification_keeper.data.restore

import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.service.EditHistory

/**
 * What makes two archived notifications the same one: the app, the moment it
 * was posted, and its text. Restoring the same backup twice, or a backup onto
 * the phone it came from, used to add every row again.
 */
data class NotificationKey(
    val packageName: String,
    val timestamp: Long,
    val title: String?,
    val content: String?,
)

object RestoreDedup {
    /**
     * What [row] was in a backup made before its sender edited it: the same
     * message, with each text it had.
     */
    fun beforeEdits(row: NotificationEntity): List<NotificationKey> =
        EditHistory.texts(row.earlierText).map { NotificationKey(row.packageName, row.timestamp, row.title, it) }

    /**
     * The rows of [incoming] whose key is neither already in [existing] nor
     * repeated earlier in [incoming] itself, in their original order.
     */
    fun <T> newOnly(incoming: List<T>, existing: Collection<NotificationKey>, keyOf: (T) -> NotificationKey): List<T> {
        val seen = HashSet(existing)
        return incoming.filter { seen.add(keyOf(it)) }
    }
}
