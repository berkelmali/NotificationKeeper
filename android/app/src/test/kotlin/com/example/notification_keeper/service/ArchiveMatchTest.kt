package com.example.notification_keeper.service

import com.example.notification_keeper.data.entity.NotificationEntity
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ArchiveMatchTest {
    private fun row(id: Long, title: String?, content: String?, shredded: Boolean = false) = NotificationEntity(
        id = id,
        packageName = "com.whatsapp",
        title = title,
        content = content,
        subText = null,
        timestamp = 5_000,
        category = "msg",
        groupKey = null,
        isGroupSummary = false,
        messagingUser = null,
        codeShredded = shredded,
    )

    private fun find(rows: List<NotificationEntity>, chat: String?, text: String?, nth: Int = 1): Long? {
        val row = ArchiveMatch.find(rows, chat, text, nth)
        // What the listener remembers of a message has to lead to the same row.
        val moment = CaptureMemory.Moment.of(CaptureMemory.messageId(5_000, text, nth))!!
        assertEquals(row?.id, ArchiveMatch.find(rows, chat, moment)?.id)
        return row?.id
    }

    @Test
    fun `a message is found by its chat and text, whoever wrote last and however many were unread`() {
        val rows = listOf(row(1, "Aile (3 mesaj): Babam", "Tamam"), row(2, "Aile: Annem", "Olur"))
        assertEquals(1L, find(rows, "Aile", "Tamam"))
        assertEquals(2L, find(rows, "Aile", "Olur"))
        assertNull(find(rows, "Aile", "Peki"))
    }

    @Test
    fun `one text forwarded to two groups in the same second is two messages`() {
        val rows = listOf(row(1, "Aile: Ayşe", "Yarın toplantı var"))
        assertNull(find(rows, "İş", "Yarın toplantı var"))
        val both = rows + row(2, "İş: Ayşe", "Yarın toplantı var")
        assertEquals(1L, find(both, "Aile", "Yarın toplantı var"))
        assertEquals(2L, find(both, "İş", "Yarın toplantı var"))
    }

    @Test
    fun `every photo of an album has a row of its own`() {
        val rows = listOf(row(1, "Ayşe", "Fotoğraf"), row(2, "Ayşe", "Fotoğraf"))
        assertEquals(1L, find(rows, "Ayşe", "Fotoğraf", nth = 1))
        assertEquals(2L, find(rows, "Ayşe", "Fotoğraf", nth = 2))
        assertNull(find(rows, "Ayşe", "Fotoğraf", nth = 3))
    }

    @Test
    fun `a photo without a word is found by the row kept before it had loaded`() {
        for (empty in listOf(null, "", " "))
            assertEquals(1L, find(listOf(row(1, "Ayşe", empty)), "Ayşe", ArchiveMatch.PICTURE_TEXT))
        assertNull(find(listOf(row(1, "Ayşe", "Bak")), "Ayşe", ArchiveMatch.PICTURE_TEXT))
        assertNull(find(listOf(row(1, "Ayşe", null)), "Ayşe", "Bak"))
    }

    @Test
    fun `a shredded code is still the same message`() {
        val rows = listOf(row(1, "555-0501", "Kodunuz: ••• •••", shredded = true))
        assertEquals(1L, find(rows, "555-0501", "Kodunuz: 482 913"))
        // Older versions wiped the sender's number as well.
        val wiped = listOf(row(1, "555-••••", "Kodunuz: ••• •••", shredded = true))
        assertEquals(1L, find(wiped, "555-0501", "Kodunuz: 482 913"))
        // Not a message that happens to have come in the same second.
        assertNull(ArchiveMatch.find(rows, "555-0501", "Nasılsın?"))
        assertNull(find(rows, "Ayşe", "Kodunuz: 482 913"))
    }

    @Test
    fun `an edited message is found by what it says and by what it said`() {
        val rows = listOf(row(1, "Ayşe", "Dokuzda").copy(earlierText = EditHistory.add("Yedide", "Sekizde")))
        for (text in listOf("Yedide", "Sekizde", "Dokuzda")) assertEquals(1L, find(rows, "Ayşe", text))
        assertNull(find(rows, "Ayşe", "Onda"))
    }

    @Test
    fun `a caption that comes twice is told from another message`() {
        assertTrue(ArchiveMatch.repeatsCaption("\uD83D\uDDBC Güzel çıkmış", "Güzel çıkmış"))
        assertTrue(ArchiveMatch.repeatsCaption("Güzel çıkmış", "Güzel çıkmış"))
        // A short word that the photo's text happens to end with.
        assertFalse(ArchiveMatch.repeatsCaption("\uD83D\uDCF7 Photo", "o"))
        assertFalse(ArchiveMatch.repeatsCaption("\uD83D\uDDBC Güzel çıkmış", "çıkmış"))
        assertFalse(ArchiveMatch.repeatsCaption("\uD83D\uDCF7", null))
        assertFalse(ArchiveMatch.repeatsCaption(null, "Güzel"))
    }

    @Test
    fun `a notification without a title is found too`() {
        assertEquals(1L, find(listOf(row(1, null, "Güncelleme hazır")), null, "Güncelleme hazır"))
    }
}
