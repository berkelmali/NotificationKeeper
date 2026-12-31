package com.example.notification_keeper.data.restore

import com.example.notification_keeper.data.dao.NotificationDao
import com.example.notification_keeper.data.entity.NotificationEntity

/** Puts the notifications of a backup back into the archive. */
object Restore {
    /** @property ids the row each notification of the backup is now, in the backup's order. */
    class Restored(val ids: LongArray, val added: Int)

    /**
     * Those already in the archive (the same backup restored twice, or onto the
     * phone it came from) are not added again.
     *
     * Their own ids are not read back: with fresh ones they cannot collide with
     * what is here. Nor are the paths of their photos and files, which are those
     * of another phone: the files come after (see MediaBackup).
     */
    suspend fun add(dao: NotificationDao, items: List<Map<String, Any?>>): Restored {
        val rows = items.map(::row)
        if (rows.isEmpty()) return Restored(LongArray(0), 0)
        val keys = rows.map(NotificationKey::of)
        val first = rows.minOf { it.timestamp }
        val last = rows.maxOf { it.timestamp }
        val edited = dao.getEditedBetween(first, last + RestoreDedup.MOVED_MS)
        val existing = dao.getKeysBetween(first, last).map { it.key to it.id } + RestoreDedup.beforeEdits(edited, keys)
        val places = RestoreDedup.placesOf(keys, existing)
        val added = dao.insertAll(rows.filterIndexed { i, _ -> places[i] == null })
        val fresh = added.iterator()
        return Restored(LongArray(rows.size) { places[it] ?: fresh.next() }, added.size)
    }

    private fun row(m: Map<String, Any?>) = NotificationEntity(
        packageName = m["packageName"] as? String ?: "",
        title = m["title"] as? String,
        content = m["content"] as? String,
        subText = m["subText"] as? String,
        timestamp = (m["timestamp"] as? Number)?.toLong() ?: 0L,
        category = m["category"] as? String,
        groupKey = m["groupKey"] as? String,
        isGroupSummary = m["isGroupSummary"] as? Boolean ?: false,
        messagingUser = m["messagingUser"] as? String,
        isRead = m["isRead"] as? Boolean ?: false,
        isStarred = m["isStarred"] as? Boolean ?: false,
        tags = m["tags"] as? String,
        isOtp = m["isOtp"] as? Boolean ?: false,
        extractedCode = m["extractedCode"] as? String,
        isPriorityFlagged = m["isPriorityFlagged"] as? Boolean ?: false,
        recalledAt = (m["recalledAt"] as? Number)?.toLong(),
        codeShredded = m["codeShredded"] as? Boolean ?: false,
        isOwn = m["isOwn"] as? Boolean ?: false,
        earlierText = m["earlierText"] as? String,
        sourceDevice = m["sourceDevice"] as? String,
    )
}
