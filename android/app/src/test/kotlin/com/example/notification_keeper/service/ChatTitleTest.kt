package com.example.notification_keeper.service

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ChatTitleTest {
    private fun conversation(title: String?) = ChatTitle.conversation(title, bareCounts = false)

    @Test
    fun `a group message is filed under the group and whoever wrote it`() {
        // Android's own title names whoever wrote last, for every message.
        val group = conversation("Aile (3 mesaj)")
        assertEquals("Aile", group)
        assertEquals("Aile: Annem", ChatTitle.of("Aile (3 mesaj): Babam", group, "Annem"))
        assertEquals("Aile: Babam", ChatTitle.of("Aile (3 mesaj): Babam", group, "Babam"))
    }

    @Test
    fun `an own reply in a group is filed under the group`() {
        assertEquals("Aile", ChatTitle.of("Aile: Babam", "Aile", null))
    }

    @Test
    fun `a chat with one person keeps that person's name`() {
        assertEquals("Ayşe", ChatTitle.of("Ayşe", null, "Ayşe"))
        // Some apps name the conversation after the person too.
        assertEquals("Ayşe", ChatTitle.of("Ayşe (2 messages): Ayşe", conversation("Ayşe (2 messages)"), "Ayşe"))
        // The count was the notification's, not the message's.
        assertEquals("Ayşe", ChatTitle.of("Ayşe (2 mesaj)", null, "Ayşe"))
    }

    @Test
    fun `an unread count is not part of a name`() {
        for (title in listOf(
            "Aile (3 messages)", "Aile (2 mesaj)", "Aile (2 yeni mesaj)", "Aile (1 MESAJ)", "Aile (3 ileti)",
            "Aile (3 Nachrichten)", "Aile (3 mensajes)", "Aile (3 mensagens)", "Aile (2 сообщения)",
            "Aile (3 رسائل)", "Aile (3 件のメッセージ)", "Aile (3 条消息)",
        )) assertEquals(title, "Aile", conversation(title))
    }

    @Test
    fun `any other number in brackets is`() {
        // Cut off, two groups would be filed as one for good.
        for (title in listOf(
            "Veliler (2. sınıf)", "Veliler (3. sınıf)", "Mezunlar (2019)", "Sınıf (12 A)", "Ekip (İstanbul)",
            "Satış (2)", "Apartman (5 daire)", "Kulüp (2 iletişim)",
        )) assertEquals(title, conversation(title))
    }

    @Test
    fun `a number alone is a count only on phones where Telegram writes it`() {
        assertEquals("Aile", ChatTitle.conversation("Aile (3)", bareCounts = true))
        assertEquals("Mezunlar (2019)", ChatTitle.conversation("Mezunlar (2019)", bareCounts = true))
        assertNull(ChatTitle.conversation("(3)", bareCounts = true))
    }

    @Test
    fun `marks around a name written right to left are dropped`() {
        assertEquals("عائلة", conversation("\u202Bعائلة\u202C"))
    }

    @Test
    fun `no name is no conversation`() {
        assertNull(conversation(null))
        assertNull(conversation("  "))
    }

    @Test
    fun `a row belongs to its chat whoever wrote it, and whatever the count was`() {
        for (title in listOf("Aile", "Aile: Annem", "Aile (3 mesaj): Babam", "Aile (2 messages)"))
            assertTrue(title, ChatTitle.isIn(title, "Aile"))
        for (title in listOf("Ailem", "İş: Aile", "Aile (2)", null))
            assertFalse("$title", ChatTitle.isIn(title, "Aile"))
        assertTrue(ChatTitle.isIn(null, null))
        assertFalse(ChatTitle.isIn("Aile", null))
    }
}
