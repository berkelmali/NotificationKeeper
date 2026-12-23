package com.example.notification_keeper.media

import com.example.notification_keeper.media.MediaMatcher.Found
import com.example.notification_keeper.media.MediaMatcher.Waiting
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class MediaMatcherTest {
    private val t0 = 1_800_000_000_000L

    private fun waiting(id: Long, text: String, at: Long) = Waiting(id, MediaKind.of(text)!!, text, t0 + at)
    private fun file(name: String, at: Long) = Found(name, name, t0 + at)
    private fun match(waiting: List<Waiting>, files: List<Found>) =
        MediaMatcher.match(waiting, files).mapValues { it.value.name }

    @Test
    fun `the emoji in front says what a message brought, in every language`() {
        assertEquals(MediaKind.PHOTO, MediaKind.of("📷 Fotoğraf"))
        assertEquals(MediaKind.PHOTO, MediaKind.of("🖼️ Tatil"))
        assertEquals(MediaKind.VOICE, MediaKind.of("🎤 Voice message (0:05)"))
        assertEquals(MediaKind.VIDEO, MediaKind.of("🎥 Video"))
        assertEquals(MediaKind.DOCUMENT, MediaKind.of("📄 Fatura Aralık.pdf"))
        assertNull(MediaKind.of("Bugün 📷 çektim"))
        assertNull(MediaKind.of(null))
    }

    @Test
    fun `each message gets the first file of its kind that came with it`() {
        val waiting = listOf(waiting(1, "🎤 Sesli mesaj", 0), waiting(2, "🎥 Video", 1_000), waiting(3, "🎤 Sesli mesaj", 60_000))
        val files = listOf(
            file("VID-20261223-WA0002.mp4", 30_000), file("PTT-20261223-WA0001.opus", 800), file("PTT-20261223-WA0003.opus", 61_000),
        )
        assertEquals(
            mapOf(1L to "PTT-20261223-WA0001.opus", 2L to "VID-20261223-WA0002.mp4", 3L to "PTT-20261223-WA0003.opus"),
            match(waiting, files)
        )
    }

    @Test
    fun `a message whose file never came does not take the next one's`() {
        val waiting = listOf(waiting(1, "🎤 Sesli mesaj", 0), waiting(2, "🎤 Sesli mesaj", 53_000))
        assertEquals(mapOf(2L to "PTT-2.opus"), match(waiting, listOf(file("PTT-2.opus", 55_000))))
        // Also when both have come: each is closest to its own.
        val late = listOf(waiting(1, "🎤 Sesli mesaj", 0), waiting(2, "🎤 Sesli mesaj", 15_000))
        assertEquals(mapOf(1L to "a.opus", 2L to "b.opus"), match(late, listOf(file("a.opus", 5_000), file("b.opus", 20_000))))
    }

    @Test
    fun `files of a burst go to its messages in order`() {
        val waiting = listOf(waiting(1, "📷 Photo", 0), waiting(2, "📷 Photo", 2_000), waiting(3, "📷 Photo", 4_000))
        assertEquals(mapOf(1L to "a.jpg"), match(waiting, listOf(file("a.jpg", 6_000))))
        val files = listOf(file("a.jpg", 6_000), file("b.jpg", 7_000), file("c.jpg", 90_000))
        assertEquals(mapOf(1L to "a.jpg", 2L to "b.jpg", 3L to "c.jpg"), match(waiting, files))
    }

    @Test
    fun `what is downloaded when a chat is opened goes to its messages`() {
        val hour = 3_600_000L
        fun opened(id: Long, at: Long, opened: Long, deleted: Long = Long.MAX_VALUE) =
            Waiting(id, MediaKind.PHOTO, "📷 Photo", t0 + at, deleted = deleted, opened = t0 + opened)
        val two = listOf(opened(1, 0, hour), opened(2, 60_000, hour), waiting(3, "📷 Photo", 120_000))
        assertTrue("which of the two?", match(two, listOf(file("a.jpg", hour + 5_000))).isEmpty())
        val files = listOf(file("a.jpg", hour + 5_000), file("b.jpg", hour + 8_000))
        assertEquals(mapOf(1L to "a.jpg", 2L to "b.jpg"), match(two, files))
        assertTrue("three for two", match(two, files + file("c.jpg", hour + 9_000)).isEmpty())
        assertTrue("before it was opened", match(listOf(opened(1, 0, hour)), listOf(file("a.jpg", hour - 60_000))).isEmpty())
        // The one that has just come is nearer to its own message than to the open chat.
        assertEquals(mapOf(2L to "b.jpg"), match(listOf(opened(1, 0, hour), waiting(2, "📷 Photo", hour + 60_000)), listOf(file("b.jpg", hour + 62_000))))
        // One in a chat that was not opened does not get it either.
        assertEquals(mapOf(1L to "a.jpg"), match(listOf(opened(1, 0, hour), waiting(2, "📷 Photo", hour - 300_000)), listOf(file("a.jpg", hour + 5_000))))
        // Opened at once, it looks as if it had been deleted.
        val soon = listOf(opened(1, 0, 30_000, deleted = t0 + 30_000))
        assertEquals(mapOf(1L to "a.jpg"), match(soon, listOf(file("a.jpg", 70_000))))
        assertTrue(match(soon, listOf(file("a.jpg", 200_000))).isEmpty())
    }

    @Test
    fun `what was written after a message was deleted is not its`() {
        val deleted = Waiting(1, MediaKind.VOICE, "🎤 Sesli mesaj", t0, deleted = t0 + 5_000)
        assertTrue(match(listOf(deleted), listOf(file("a.opus", 6_000))).isEmpty())
        assertEquals(1, match(listOf(deleted), listOf(file("a.opus", 4_000))).size)
    }

    @Test
    fun `a message found later takes the file that came while the app was off`() {
        val caught = Waiting(1, MediaKind.VOICE, "🎤 Sesli mesaj", arrived = t0 + 3_600_000, sent = t0)
        assertEquals(1, match(listOf(caught), listOf(file("a.opus", 3_000))).size)
    }

    @Test
    fun `a file from before the message, or from long after it, is another one's`() {
        val photo = listOf(waiting(1, "📷 Photo", 0))
        assertTrue(match(photo, listOf(file("IMG-1.jpg", -60_000))).isEmpty())
        assertTrue(match(photo, listOf(file("IMG-1.jpg", MediaMatcher.AFTER_MS + 1))).isEmpty())
        assertEquals(1, match(photo, listOf(file("IMG-1.jpg", -5_000))).size)
    }

    @Test
    fun `a document goes by its name, and takes no other`() {
        val waiting = listOf(waiting(1, "📄 Fatura Aralık.pdf (2 sayfa)", 0), waiting(2, "📄 sözleşme.docx", 100))
        val files = listOf(file("sözleşme.docx", 3_000), file("Fatura Aralık.pdf", 4_000))
        assertEquals(mapOf(1L to "Fatura Aralık.pdf", 2L to "sözleşme.docx"), match(waiting, files))
        assertTrue(match(waiting.take(1), files.take(1)).isEmpty())
    }

    @Test
    fun `no message gets a file of another kind`() {
        assertFalse(MediaKind.VOICE.fits("VID-20261223-WA0002.mp4"))
        assertTrue(MediaKind.VOICE.fits("PTT-20261223-WA0002.OPUS"))
        assertTrue(match(listOf(waiting(1, "🎤 Sesli mesaj", 0)), listOf(file("IMG-1.jpg", 500))).isEmpty())
    }
}
