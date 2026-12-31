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

/** The key of a row that is in the archive, and which row that is. */
data class KeptKey(
    val id: Long,
    val packageName: String,
    val timestamp: Long,
    val title: String?,
    val content: String?,
    val sourceDevice: String? = null,
) {
    val key get() = NotificationKey(packageName, timestamp, title, content, sourceDevice)
}

object RestoreDedup {
    /** How much later an edited message can be than it was: Signal gives it a new time. */
    const val MOVED_MS = 60_000L

    /**
     * What in [incoming] is one of the [edited] messages as it was before: it is
     * in a backup made before its sender edited it. With the row it is now.
     */
    fun beforeEdits(edited: List<NotificationEntity>, incoming: List<NotificationKey>): List<Pair<NotificationKey, Long>> {
        val byText = incoming.groupBy { it.copy(timestamp = 0) }
        return edited.flatMap { row ->
            EditHistory.texts(row.earlierText)
                .flatMap { byText[NotificationKey(row.packageName, 0, row.title, it, row.sourceDevice)].orEmpty() }
                .filter { it.timestamp in row.timestamp - MOVED_MS..row.timestamp }
                .map { it to row.id }
        }
    }

    /**
     * For each of [incoming] the row it is in the archive already, or null when it
     * is not there.
     *
     * The photos of an album have the moment and the text in common, and so have
     * messages that were kept without theirs: the second of them in a backup is
     * the second one here. Taken for one, all but the first photo would be lost.
     */
    fun placesOf(incoming: List<NotificationKey>, existing: List<Pair<NotificationKey, Long>>): List<Long?> {
        val left = HashMap<NotificationKey, ArrayDeque<Long>>()
        for ((key, id) in existing) left.getOrPut(key) { ArrayDeque() }.add(id)
        return incoming.map { left[it]?.removeFirstOrNull() }
    }
}
