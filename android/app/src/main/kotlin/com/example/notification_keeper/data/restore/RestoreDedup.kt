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
    val sourceDevice: String? = null,
) {
    companion object {
        fun of(row: NotificationEntity) = NotificationKey(row.packageName, row.timestamp, row.title, row.content, row.sourceDevice)
    }
}

object RestoreDedup {
    /** How much later an edited message can be than it was: Signal gives it a new time. */
    const val MOVED_MS = 60_000L

    /**
     * What in [incoming] is one of the [edited] messages as it was before: it is
     * in a backup made before its sender edited it.
     */
    fun beforeEdits(edited: List<NotificationEntity>, incoming: List<NotificationKey>): List<NotificationKey> {
        val byText = incoming.groupBy { it.copy(timestamp = 0) }
        return edited.flatMap { row ->
            EditHistory.texts(row.earlierText)
                .flatMap { byText[NotificationKey(row.packageName, 0, row.title, it, row.sourceDevice)].orEmpty() }
                .filter { it.timestamp in row.timestamp - MOVED_MS..row.timestamp }
        }
    }

    /**
     * The rows of [incoming] whose key is neither already in [existing] nor
     * repeated earlier in [incoming] itself, in their original order.
     */
    fun <T> newOnly(incoming: List<T>, existing: Collection<NotificationKey>, keyOf: (T) -> NotificationKey): List<T> {
        val seen = HashSet(existing)
        return incoming.filter { seen.add(keyOf(it)) }
    }
}
