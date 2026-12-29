package com.example.notification_keeper.service

import com.example.notification_keeper.service.CaptureMemory.Companion.messageId
import com.example.notification_keeper.service.CaptureMemory.Said
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class CaptureMemoryTest {
    private val chat = "0|com.whatsapp|1|ayse@s.whatsapp.net|10123"
    private val other = "0|com.whatsapp|1|aile@g.us|10123"

    private val first = CaptureMemory.messageId(1_000, "Akşam sekizde?")
    private val second = CaptureMemory.messageId(2_000, "Geliyor musun?")
    private val third = CaptureMemory.messageId(3_000, "Haber ver")

    /** Every message that says [was] says [now] from now on. */
    private fun CaptureMemory.reword(was: String, now: String) = reword { _, said ->
        said.filter { it.textHash == was.hashCode() }.associateWith { Said(0, now.hashCode()) }
    }

    @Test
    fun `a reworded message keeps its place, its picture and its number`() {
        val memory = CaptureMemory()
        val ids = listOf(messageId(1, "a"), messageId(2, "kod 1111"), messageId(2, "kod 2222"), messageId(2, "kod 2222", 2), messageId(3, "b"))
        memory.remember(chat, ids + CaptureMemory.pictureId(ids[1]), postTime = 5)
        assertTrue(memory.reword("kod 1111", "kod ••••"))
        assertTrue(memory.reword("kod 2222", "kod ••••"))
        assertFalse(memory.reword("kod 1111", "kod ••••"))
        val said = Said(0, "kod ••••".hashCode())
        val known = memory.known(chat, ids, listOf(null, said, said, said, null))
        assertEquals(listOf(ids[0], messageId(2, "kod ••••"), messageId(2, "kod ••••", 2), messageId(2, "kod ••••", 3), ids[4]), known)
        assertTrue(memory.has(chat, CaptureMemory.pictureId(known[1])))
        assertEquals(emptyList<String>(), memory.unseen(chat, known))
        // Another code of that moment is another message, and so is one of another moment.
        val more = messageId(2, "kod 3333")
        assertEquals(known + more, memory.known(chat, ids + more, listOf(null, said, said, said, null, said)))
        assertEquals(listOf(messageId(9, "kod 1111")), memory.known(chat, listOf(messageId(9, "kod 1111")), listOf(said)))
    }

    @Test
    fun `an app that stamps its messages anew does not delete a reworded one`() {
        val memory = CaptureMemory()
        memory.remember(chat, listOf(messageId(1, "a"), messageId(2, "kod 1111")), postTime = 5)
        memory.reword("kod 1111", "kod ••••")
        val now = listOf(messageId(1, "a"), messageId(8, "kod 1111"))
        assertEquals(emptyList<String>(), memory.takenBack(chat, now, listOf(null, Said(0, "kod ••••".hashCode()))))
        assertEquals(listOf(messageId(2, "kod ••••")), memory.takenBack(chat, listOf(messageId(1, "a"), messageId(8, "c"))))
    }

    @Test
    fun `the first post of a chat gives every message in it, as after a burst`() {
        val memory = CaptureMemory()
        assertEquals(listOf(first, second, third), memory.unseen(chat, listOf(first, second, third)))
    }

    @Test
    fun `a chat posted again with its history gives only the new message`() {
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first, second))
        assertEquals(listOf(third), memory.unseen(chat, listOf(first, second, third)))
    }

    @Test
    fun `a message the user deleted is not taken again from the next re-post`() {
        // The archive no longer has it, but this notification already gave it once.
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first))
        assertEquals(listOf(second), memory.unseen(chat, listOf(first, second)))
    }

    @Test
    fun `a message that arrived late, with an older time, is still new`() {
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first, third))
        assertEquals(listOf(second), memory.unseen(chat, listOf(first, second, third)))
    }

    @Test
    fun `each notification is remembered on its own`() {
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first))
        assertEquals(listOf(first), memory.unseen(other, listOf(first)))
        assertTrue(memory.has(chat, first))
        assertFalse(memory.has(other, first))
    }

    @Test
    fun `the same text at another time, or another text at the same time, is another message`() {
        assertNotEquals(CaptureMemory.messageId(1_000, "Tamam"), CaptureMemory.messageId(1_001, "Tamam"))
        assertNotEquals(CaptureMemory.messageId(1_000, "Tamam"), CaptureMemory.messageId(1_000, "Tamam mı?"))
        assertEquals(CaptureMemory.messageId(1_000, "Tamam"), CaptureMemory.messageId(1_000, "Tamam"))
    }

    @Test
    fun `a notification posted again later is a new one, the same post is not`() {
        val battery = CaptureMemory.plainId(5_000, "Pil %15", "Güç tasarrufu önerilir")
        assertEquals(battery, CaptureMemory.plainId(5_000, "Pil %15", "Güç tasarrufu önerilir"))
        assertNotEquals(battery, CaptureMemory.plainId(9_000, "Pil %15", "Güç tasarrufu önerilir"))
        assertNotEquals(battery, CaptureMemory.plainId(5_000, null, "Güç tasarrufu önerilir"))
    }

    @Test
    fun `the memory survives the app being stopped`() {
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first, second))
        memory.remember(other, emptyList())

        val restored = CaptureMemory.decode(memory.encode())

        assertEquals(listOf(third), restored.unseen(chat, listOf(first, second, third)))
        assertEquals(emptyList<String>(), restored.unseen(other, emptyList()))
        assertFalse(restored.remember(chat, listOf(second, first)))
    }

    @Test
    fun `only the most recently seen notifications are remembered`() {
        val memory = CaptureMemory(capacity = 2)
        memory.remember("a", listOf(first))
        memory.remember("b", listOf(first))
        memory.has("a", first) // seen again: now the most recent
        memory.remember("c", listOf(first))

        assertTrue(memory.has("a", first))
        assertFalse(memory.has("b", first))
        assertTrue(memory.has("c", first))
    }

    @Test
    fun `only a change is worth saving`() {
        val memory = CaptureMemory()
        assertTrue(memory.remember(chat, listOf(first)))
        assertFalse(memory.remember(chat, listOf(first)))
        assertTrue(memory.remember(chat, listOf(first, second)))
    }

    @Test
    fun `an unreadable saved memory starts empty instead of failing`() {
        assertEquals(listOf(first), CaptureMemory.decode(null).unseen(chat, listOf(first)))
        assertEquals(listOf(first), CaptureMemory.decode("").unseen(chat, listOf(first)))
        assertEquals(listOf(first), CaptureMemory.decode("garbage\nmore").unseen(chat, listOf(first)))
    }

    // --- Deleted messages: what a chat posted again no longer has ---

    @Test
    fun `a message gone from the middle or the end of a chat was deleted`() {
        // Telegram deletes a message by posting the chat again without it.
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first, second, third))
        assertEquals(listOf(second), memory.takenBack(chat, listOf(first, third)))
        assertEquals(listOf(third), memory.takenBack(chat, listOf(first, second)))
        assertEquals(listOf(second, third), memory.takenBack(chat, listOf(first)))
    }

    @Test
    fun `messages leaving from the top were read or pushed out, not deleted`() {
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first, second, third))
        val fourth = CaptureMemory.messageId(4_000, "Tamam")
        assertEquals(emptyList<String>(), memory.takenBack(chat, listOf(second, third)))
        assertEquals(emptyList<String>(), memory.takenBack(chat, listOf(third, fourth)))
        assertEquals(emptyList<String>(), memory.takenBack(chat, listOf(fourth)))
    }

    @Test
    fun `an edited message was not deleted`() {
        // The same moment with another text.
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first, second))
        val edited = CaptureMemory.messageId(2_000, "Geliyor musunuz?")
        assertEquals(emptyList<String>(), memory.takenBack(chat, listOf(first, edited)))
    }

    @Test
    fun `an edited message keeps its place and, in most apps, its time`() {
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first, second, third), postTime = 3_100)
        val edited = CaptureMemory.messageId(2_000, "Geliyor musunuz?")
        assertEquals(mapOf(edited to second), memory.edited(chat, listOf(first, edited, third)))
        // Also when a new message came, or an older one left, at the same time.
        val fourth = CaptureMemory.messageId(4_000, "?")
        assertEquals(mapOf(edited to second), memory.edited(chat, listOf(first, edited, third, fourth)))
        assertEquals(mapOf(edited to second), memory.edited(chat, listOf(edited, third)))
        assertEquals(emptyMap<String, String>(), memory.edited(chat, listOf(first, second, third, fourth)))
    }

    @Test
    fun `in Signal an edited message has the time its first version arrived`() {
        // Written at 2.0 s, on the phone at 2.4 s, in the notification at 2.5 s.
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first, second), postTime = 2_500)
        val edited = CaptureMemory.messageId(2_400, "Geliyor musunuz?")
        assertEquals(mapOf(edited to second), memory.edited(chat, listOf(first, edited)))
        assertEquals(emptyList<String>(), memory.takenBack(chat, listOf(first, edited)))
    }

    @Test
    fun `a message deleted while a new one came was not edited`() {
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first, second), postTime = 2_500)
        val new = CaptureMemory.messageId(2_900, "Neyse, boş ver")
        assertEquals(emptyMap<String, String>(), memory.edited(chat, listOf(first, new)))
        assertEquals(listOf(second), memory.takenBack(chat, listOf(first, new)))
    }

    @Test
    fun `a message is still there when it was edited, so what is gone after it was deleted`() {
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first, second), postTime = 2_500)
        val edited = CaptureMemory.messageId(1_000, "Akşam dokuzda?")
        assertEquals(listOf(second), memory.takenBack(chat, listOf(edited)))
    }

    @Test
    fun `a burst in one second that pushes the oldest message out edits nothing`() {
        val memory = CaptureMemory()
        val burst = (1..4).map { CaptureMemory.messageId(5_000, "satır $it") }
        memory.remember(chat, burst.take(3), postTime = 5_100)
        assertEquals(emptyMap<String, String>(), memory.edited(chat, burst.drop(1)))
        assertEquals(emptyList<String>(), memory.takenBack(chat, burst.drop(1)))
    }

    @Test
    fun `after a notification went away, what comes next is a new message`() {
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first), postTime = 1_100)
        memory.removed(chat, 1_100)
        assertEquals(
            emptyMap<String, String>(),
            memory.edited(chat, listOf(CaptureMemory.messageId(1_000, "Akşam dokuzda?")))
        )
    }

    @Test
    fun `messages an app gives no time to are never taken for edited`() {
        val memory = CaptureMemory()
        memory.remember(chat, listOf(CaptureMemory.messageId(0, "bir")), postTime = 10)
        assertEquals(emptyMap<String, String>(), memory.edited(chat, listOf(CaptureMemory.messageId(0, "iki"))))
    }

    @Test
    fun `after the app was stopped, an edit is known by its time, and nothing else is claimed`() {
        val before = CaptureMemory()
        before.remember(chat, listOf(first, second), postTime = 2_500)
        val memory = CaptureMemory.decode(before.encode())
        val edited = CaptureMemory.messageId(2_000, "Geliyor musunuz?")
        assertEquals(mapOf(edited to second), memory.edited(chat, listOf(first, edited)))
        // Edited in Signal, or deleted and followed by a new one: nobody can say.
        val unclear = CaptureMemory.messageId(2_400, "Geliyor musunuz?")
        assertEquals(emptyMap<String, String>(), memory.edited(chat, listOf(first, unclear)))
        assertEquals(emptyList<String>(), memory.takenBack(chat, listOf(first, unclear)))
        // Nothing came into its place.
        assertEquals(listOf(second), memory.takenBack(chat, listOf(first)))
    }

    @Test
    fun `an app that stamps its messages anew on every post deletes nothing`() {
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first, second))
        val restamped = CaptureMemory.messageId(2_500, "Geliyor musun?")
        assertEquals(emptyList<String>(), memory.takenBack(chat, listOf(first, restamped)))
    }

    @Test
    fun `of two messages in one second, only the one that is gone was deleted`() {
        // WhatsApp keeps time in whole seconds.
        val memory = CaptureMemory()
        val a = CaptureMemory.messageId(5_000, "bir")
        val b = CaptureMemory.messageId(5_000, "iki")
        memory.remember(chat, listOf(a, b, CaptureMemory.messageId(6_000, "üç")))
        assertEquals(listOf(b), memory.takenBack(chat, listOf(a, CaptureMemory.messageId(6_000, "üç"))))
    }

    @Test
    fun `the first sight of a chat deletes nothing`() {
        assertEquals(emptyList<String>(), CaptureMemory().takenBack(chat, listOf(first)))
    }

    @Test
    fun `a notice takes the place of the message with the same time`() {
        // Signal and WhatsApp swap the text of the message for a notice.
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first, second, third))
        val notice = CaptureMemory.messageId(2_000, "Bu mesaj silindi")
        val now = listOf(first, notice, third)
        assertEquals(mapOf(notice to second), memory.replacedBy(chat, listOf(notice), now))
        // On its own it would look like an edit.
        assertEquals(emptyList<String>(), memory.takenBack(chat, now))
    }

    @Test
    fun `an album deleted at once is replaced by as many notices`() {
        val memory = CaptureMemory()
        val photos = (1..3).map { CaptureMemory.messageId(5_000, "Photo", it) }
        memory.remember(chat, listOf(first) + photos)
        val notices = (1..3).map { CaptureMemory.messageId(5_000, "Bu mesaj silindi", it) }
        assertEquals(notices.zip(photos).toMap(), memory.replacedBy(chat, notices, listOf(first) + notices))
    }

    @Test
    fun `one photo of an album was deleted, but nobody can say which`() {
        val memory = CaptureMemory()
        val photos = (1..3).map { CaptureMemory.messageId(5_000, "Photo", it) }
        memory.remember(chat, listOf(first) + photos + third)
        // The third is only the last one because two are left.
        assertEquals(emptyList<String>(), memory.takenBack(chat, listOf(first) + photos.take(2) + third))
        val notice = CaptureMemory.messageId(5_000, "Bu mesaj silindi")
        val now = listOf(first, photos[0], notice, photos[1], third)
        assertEquals(emptyMap<String, String>(), memory.replacedBy(chat, listOf(notice), now))
        // All of them gone is clear.
        assertEquals(photos, memory.takenBack(chat, listOf(first, third)))
    }

    @Test
    fun `a notice that was there before is not news`() {
        val memory = CaptureMemory()
        val notice = CaptureMemory.messageId(2_000, "Bu mesaj silindi")
        memory.remember(chat, listOf(first, notice), postTime = 10)
        assertEquals(emptyMap<String, String>(), memory.replacedBy(chat, listOf(notice), listOf(notice)))
        assertEquals(null, memory.probablyReplacedBy(chat, notice, listOf(notice)))
    }

    @Test
    fun `a notice with a time of its own probably stands for the only message that is gone`() {
        val memory = CaptureMemory()
        val notice = CaptureMemory.messageId(9_000, "Bu mesaj silindi")
        memory.remember(chat, listOf(first), postTime = 10)
        assertEquals(emptyMap<String, String>(), memory.replacedBy(chat, listOf(notice), listOf(notice)))
        assertEquals(first, memory.probablyReplacedBy(chat, notice, listOf(notice)))
        // One of two: it cannot be told which.
        memory.remember(chat, listOf(first, second), postTime = 20)
        assertEquals(null, memory.probablyReplacedBy(chat, notice, listOf(notice)))
    }

    @Test
    fun `after a notification went away, the next one that reads like a notice is what somebody wrote`() {
        // "Selam" was read at ten; at twelve the same person writes "Mesaj silindi".
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first), postTime = 10)
        memory.removed(chat, 10)
        val typed = CaptureMemory.messageId(9_000, "Mesaj silindi")
        assertEquals(null, memory.probablyReplacedBy(chat, typed, listOf(typed)))
        assertEquals(listOf(typed), memory.unseen(chat, listOf(typed)))
        // Nor is it known after a restart whether it was still showing.
        val restarted = CaptureMemory.decode(memory.encode())
        assertEquals(null, restarted.probablyReplacedBy(chat, typed, listOf(typed)))
    }

    @Test
    fun `a notification posted again after an older post of it went away is still showing`() {
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first), postTime = 20)
        memory.removed(chat, 10)
        val notice = CaptureMemory.messageId(9_000, "Bu mesaj silindi")
        assertEquals(first, memory.probablyReplacedBy(chat, notice, listOf(notice)))
    }

    @Test
    fun `outside a chat, a notice only stands for the last post under the same title`() {
        val memory = CaptureMemory()
        val message = CaptureMemory.plainId(5_000, "Ayşe", "Akşam sekizde?")
        memory.remember("sms", listOf(message), postTime = 5_000)
        val notice = CaptureMemory.plainId(8_000, "Ayşe", "Bu mesaj silindi")
        val other = CaptureMemory.plainId(8_000, "Mehmet", "Bu mesaj silindi")
        assertEquals(message, memory.probablyReplacedBy("sms", notice, listOf(notice)))
        assertEquals(null, memory.probablyReplacedBy("sms", other, listOf(other)))
    }

    // --- Which post it was ---

    @Test
    fun `a post worked through after a newer one is outdated`() {
        // Two posts milliseconds apart: compared with the second, the first
        // would seem to have lost a message.
        val memory = CaptureMemory()
        assertFalse(memory.isOutdated(chat, 100, now = 200))
        memory.remember(chat, listOf(first, second), postTime = 101)
        assertTrue(memory.isOutdated(chat, 100, now = 200))
        assertFalse(memory.isOutdated(chat, 101, now = 200))
        assertFalse(memory.isOutdated(chat, 102, now = 200))
        assertFalse(memory.isOutdated(other, 100, now = 200))
    }

    @Test
    fun `setting the clock back does not make every new post outdated`() {
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first), postTime = 9_000)
        assertFalse(memory.isOutdated(chat, 5_000, now = 5_001))
    }

    @Test
    fun `an app was stopped in between, so no post is outdated`() {
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first), postTime = 9_000)
        assertFalse(CaptureMemory.decode(memory.encode()).isOutdated(chat, 5_000, now = 10_000))
    }

    // --- Photos that load after their message ---

    @Test
    fun `a photo that comes later is new, though its message is not`() {
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first))
        val photo = CaptureMemory.pictureId(first)
        assertEquals(emptyList<String>(), memory.unseen(chat, listOf(first)))
        assertEquals(listOf(photo), memory.unseen(chat, listOf(photo)))
        memory.remember(chat, listOf(first, photo))
        assertEquals(emptyList<String>(), memory.unseen(chat, listOf(photo)))
    }

    @Test
    fun `a photo leaving with its message is not a message of its own`() {
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first, second, CaptureMemory.pictureId(second)))
        assertEquals(listOf(second), memory.takenBack(chat, listOf(first)))
        assertEquals(null, CaptureMemory.Moment.of(CaptureMemory.pictureId(second)))
    }

    @Test
    fun `deletions are still recognised after the app was stopped`() {
        val memory = CaptureMemory()
        memory.remember(chat, listOf(first, second, third, CaptureMemory.pictureId(second)))
        val restored = CaptureMemory.decode(memory.encode())
        assertEquals(listOf(second), restored.takenBack(chat, listOf(first, third)))
    }

    @Test
    fun `an id carries the moment and the text it was made of`() {
        val message = CaptureMemory.Moment.of(second)!!
        assertEquals(2_000L, message.time)
        assertEquals("Geliyor musun?".hashCode(), message.textHash)
        val plain = CaptureMemory.Moment.of(CaptureMemory.plainId(5_000, null, "Güç tasarrufu"))!!
        assertEquals(5_000L, plain.time)
        assertEquals("Güç tasarrufu".hashCode(), plain.textHash)
        assertEquals(null, CaptureMemory.Moment.of("garbage"))
        assertEquals(null, CaptureMemory.Moment.of(""))
    }

    @Test
    fun `a progress bar that moves is taken once`() {
        val memory = CaptureMemory()
        memory.remember("down", listOf(CaptureMemory.progressId(1_000, "film.mp4", "35% · 12 MB")))
        assertEquals(
            emptyList<String>(),
            memory.unseen("down", listOf(CaptureMemory.progressId(1_500, "film.mp4", "36% · 13 MB")))
        )
    }

    @Test
    fun `a progress bar that says something new is taken again`() {
        val memory = CaptureMemory()
        memory.remember("order", listOf(CaptureMemory.progressId(1_000, "Siparişiniz", "Hazırlanıyor")))
        val next = listOf(CaptureMemory.progressId(2_000, "Siparişiniz", "Yolda, 12 dk"))
        assertEquals(next, memory.unseen("order", next))
    }

    @Test
    fun `the same progress on another day is taken again`() {
        val day = 86_400_000L
        val memory = CaptureMemory()
        memory.remember("order", listOf(CaptureMemory.progressId(1_000, "Kurye", "Yolda")))
        val next = listOf(CaptureMemory.progressId(1_000 + 7 * day, "Kurye", "Yolda"))
        assertEquals(next, memory.unseen("order", next))
    }

    @Test
    fun `a progress bar that goes back and forth between two lines is taken once each`() {
        val memory = CaptureMemory()
        val fast = CaptureMemory.progressId(1_000, "film.mp4", "35% · 3 MB/s")
        val slow = CaptureMemory.progressId(1_500, "film.mp4", "36% · 980 KB/s")
        assertTrue(memory.remember("down", listOf(fast), postTime = 1, keep = 20))
        assertEquals(listOf(slow), memory.unseen("down", listOf(slow)))
        assertTrue(memory.remember("down", listOf(slow), postTime = 2, keep = 20))
        assertEquals(emptyList<String>(), memory.unseen("down", listOf(fast)))
        // Nothing new to save either.
        assertFalse(memory.remember("down", listOf(fast), postTime = 3, keep = 20))
        assertEquals(emptyList<String>(), memory.takenBack("down", listOf(slow)))
    }

    @Test
    fun `only so many lines of a progress bar are remembered`() {
        val memory = CaptureMemory()
        val lines = ('a'..'e').map { CaptureMemory.progressId(1_000, "$it.mp4", null) }
        for (line in lines) memory.remember("down", listOf(line), keep = 2)
        assertEquals(lines.takeLast(3), lines.filter { memory.has("down", it) })
    }

    @Test
    fun `what a notification held is known after it is gone, without its pictures`() {
        val memory = CaptureMemory()
        assertEquals(emptyList<String>(), memory.held("chat", 10))

        val photo = CaptureMemory.messageId(1_000, "Photo")
        val text = CaptureMemory.messageId(2_000, "Nice, right?")
        memory.remember("chat", listOf(photo, text, CaptureMemory.pictureId(photo)), postTime = 10)
        assertEquals(listOf(photo, text), memory.held("chat", 10))

        // Read elsewhere: only what the last post still had counts.
        memory.remember("chat", listOf(text), postTime = 20)
        assertEquals(listOf(text), memory.held("chat", 20))
    }

    @Test
    fun `what another post held says nothing about the one that went away`() {
        // Snoozed when it was posted, or posted again since.
        val memory = CaptureMemory()
        memory.remember("chat", listOf(first), postTime = 10)
        assertEquals(emptyList<String>(), memory.held("chat", 9))
        assertEquals(emptyList<String>(), memory.held("chat", 11))
        assertEquals(emptyList<String>(), CaptureMemory.decode(memory.encode()).held("chat", 10))
    }

    // --- Messages that look the same ---

    @Test
    fun `the photos of an album are messages of their own`() {
        val photos = (1..3).map { CaptureMemory.messageId(5_000, "Photo", it) }
        assertEquals(3, photos.toSet().size)
        // The first one is what every message was called before 2.0.6.
        assertEquals(CaptureMemory.messageId(5_000, "Photo"), photos[0])
        val memory = CaptureMemory()
        memory.remember(chat, listOf(photos[0]))
        assertEquals(photos.drop(1), memory.unseen(chat, photos))
        assertEquals(listOf(1, 2, 3), photos.map { CaptureMemory.Moment.of(it)?.nth })
        assertEquals(photos, CaptureMemory.decode(memory.apply { remember(chat, photos) }.encode()).run { photos.filter { has(chat, it) } })
    }

    @Test
    fun `an album read elsewhere photo by photo was not deleted`() {
        val memory = CaptureMemory()
        val photos = (1..3).map { CaptureMemory.messageId(5_000, "Photo", it) }
        memory.remember(chat, photos + CaptureMemory.messageId(6_000, "Nasıl?"))
        // The two left are counted from one again.
        assertEquals(
            emptyList<String>(),
            memory.takenBack(chat, photos.take(2) + CaptureMemory.messageId(6_000, "Nasıl?"))
        )
    }

    @Test
    fun `a caption that repeats what its photo says is not a message`() {
        val photo = CaptureMemory.messageId(5_000, "\uD83D\uDDBC Güzel çıkmış")
        val text = CaptureMemory.messageId(5_000, "Güzel çıkmış")
        val caption = CaptureMemory.captionId(text)
        val memory = CaptureMemory()
        memory.remember(chat, listOf(photo, caption), postTime = 10)
        assertEquals(listOf(photo), memory.held(chat, 10))
        assertEquals(emptyList<String>(), memory.takenBack(chat, listOf(photo)))
        // Before 2.0.6 it was taken as one; it did not go away with the update.
        memory.remember(chat, listOf(photo, text))
        assertEquals(emptyList<String>(), memory.takenBack(chat, listOf(photo, caption)))
    }

    // --- Pictures ---

    @Test
    fun `a photo that could not be read is asked for again`() {
        val memory = CaptureMemory()
        val picture = CaptureMemory.pictureId(first)
        memory.remember(chat, listOf(first, picture), postTime = 10)
        assertTrue(memory.forget(chat, picture))
        assertFalse(memory.forget(chat, picture))
        assertFalse(memory.forget(other, picture))
        assertEquals(listOf(picture), memory.unseen(chat, listOf(picture)))
        // The message itself is not.
        assertEquals(emptyList<String>(), memory.unseen(chat, listOf(first)))
        assertEquals(listOf(first), memory.held(chat, 10))
    }

    @Test
    fun `a picture is late only for the notification that said the same without one`() {
        val memory = CaptureMemory()
        val atFirst = CaptureMemory.plainId(1_000, "Kapı", "Hareket algılandı")
        val again = CaptureMemory.plainId(11_000, "Kapı", "Hareket algılandı")
        assertFalse(memory.lackedPicture("cam", again))
        memory.remember("cam", listOf(atFirst))
        assertTrue(memory.lackedPicture("cam", again))
        assertFalse(memory.lackedPicture("cam", CaptureMemory.plainId(11_000, "Bahçe", "Hareket algılandı")))
        assertFalse(memory.lackedPicture("cam2", again))
        // The first event had its picture: this is another one.
        memory.remember("cam", listOf(atFirst, CaptureMemory.pictureId(atFirst)))
        assertFalse(memory.lackedPicture("cam", again))
    }
}
