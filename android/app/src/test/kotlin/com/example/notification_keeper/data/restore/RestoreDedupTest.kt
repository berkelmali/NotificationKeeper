package com.example.notification_keeper.data.restore

import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.service.EditHistory
import org.junit.Assert.assertEquals
import org.junit.Test

class RestoreDedupTest {
    private fun key(app: String, at: Long, title: String?, content: String?) = NotificationKey(app, at, title, content)

    private fun newOnly(incoming: List<NotificationKey>, existing: List<NotificationKey> = emptyList()): List<NotificationKey> {
        val places = RestoreDedup.placesOf(incoming, existing.mapIndexed { i, key -> key to i.toLong() })
        return incoming.filterIndexed { i, _ -> places[i] == null }
    }

    @Test
    fun `restoring a backup onto the archive it came from adds nothing`() {
        val archive = listOf(
            key("com.whatsapp", 1_000, "Ayşe", "Akşam sekizde?"),
            key("com.whatsapp", 2_000, "Mehmet", "Toplantı yarın"),
        )
        assertEquals(emptyList<NotificationKey>(), newOnly(archive, existing = archive))
    }

    @Test
    fun `only the rows that are missing are added, in their original order`() {
        val backup = listOf(
            key("com.whatsapp", 1_000, "Ayşe", "Akşam sekizde?"),
            key("com.whatsapp", 2_000, "Mehmet", "Toplantı yarın"),
            key("com.google.android.apps.messaging", 3_000, "444-0101", "Kodunuz 731905"),
        )
        val archive = listOf(backup[1])
        assertEquals(listOf(backup[0], backup[2]), newOnly(backup, existing = archive))
    }

    @Test
    fun `the photos of an album all come back, and only once`() {
        // The same moment and the same text: a camera.
        val photo = key("com.whatsapp", 1_000, "Ayşe", "📷")
        val album = List(3) { photo.copy() }
        assertEquals(3, newOnly(album).size)
        assertEquals(1, newOnly(album, existing = album.take(2)).size)
        assertEquals(0, newOnly(album, existing = album).size)
        assertEquals(listOf(7L, 9L, null), RestoreDedup.placesOf(album, listOf(photo to 7L, photo to 9L)))
    }

    @Test
    fun `a message edited since the backup was made is not added as it was`() {
        val row = NotificationEntity(
            packageName = "com.whatsapp", title = "Ayşe", content = "Onda", subText = null, timestamp = 1_000,
            category = "msg", groupKey = null, isGroupSummary = false, messagingUser = "Ayşe",
            earlierText = EditHistory.add(EditHistory.add(null, "Sekizde"), "Dokuzda"),
        )
        val backup = listOf("Sekizde", "Dokuzda", "Yarın").map { key("com.whatsapp", 1_000, "Ayşe", it) }
        fun added(row: NotificationEntity) = newOnly(backup, existing = RestoreDedup.beforeEdits(listOf(row), backup).map { it.first })
        assertEquals(listOf(backup.last()), added(row))
        assertEquals("Signal gives it a new time", listOf(backup.last()), added(row.copy(timestamp = 4_000)))
        assertEquals("said again an hour later", backup, added(row.copy(timestamp = 3_600_000)))
        assertEquals("somebody else", backup, added(row.copy(title = "Can")))
    }

    @Test
    fun `same moment but different text is a different notification`() {
        val first = key("com.whatsapp", 1_000, "Ayşe", "Geliyorum")
        val second = key("com.whatsapp", 1_000, "Ayşe", "Beş dakika")
        assertEquals(listOf(first, second), newOnly(listOf(first, second)))
    }

    @Test
    fun `a missing title or text still matches a missing one, not an empty one`() {
        val noTitle = key("com.android.shell", 1_000, null, "Pil %15")
        assertEquals(emptyList<NotificationKey>(), newOnly(listOf(noTitle), existing = listOf(noTitle.copy())))
        assertEquals(listOf(noTitle), newOnly(listOf(noTitle), existing = listOf(noTitle.copy(title = ""))))
    }

    @Test
    fun `the same text from another app or at another time is kept`() {
        val row = key("com.whatsapp", 1_000, "Ayşe", "Tamam")
        val elsewhere = listOf(row.copy(packageName = "org.telegram.messenger"), row.copy(timestamp = 1_001))
        assertEquals(listOf(row), newOnly(listOf(row), existing = elsewhere))
    }
}
