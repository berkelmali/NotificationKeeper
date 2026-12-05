package com.example.notification_keeper.service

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
}
