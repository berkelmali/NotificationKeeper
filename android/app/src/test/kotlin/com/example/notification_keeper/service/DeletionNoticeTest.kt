package com.example.notification_keeper.service

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class DeletionNoticeTest {
    @Test
    fun `the lines WhatsApp and Signal put in place of a deleted message`() {
        for (line in listOf(
            "This message was deleted",
            "This message was deleted.",
            "Bu mesaj silindi",
            "Bu ileti silindi.",
            "\uD83D\uDEAB This message was deleted",
            "\uD83D\uDEAB Bu mesaj silindi",
            "BU MESAJ SİLİNDİ",
            "This message was deleted by admin John",
            "Bu mesaj, yönetici Ayşe tarafından silindi",
            "Message deleted",
            "Mesaj silindi",
        )) assertTrue(line, DeletionNotice.matches(line))
    }

    @Test
    fun `somebody talking about a deleted message is not a notice`() {
        for (line in listOf(
            "Bu mesaj silindi mi?",
            "Bu mesaj silindi diyor, ne yazmıştın?",
            "Why does it say this message was deleted",
            "Fotoğraf silindi",
            "Hesabınız silindi",
            "Mesajı sildim",
            "",
            "   ",
            null,
        )) assertFalse("$line", DeletionNotice.matches(line))
    }

    @Test
    fun `a long text is never a notice`() {
        assertFalse(DeletionNotice.matches("Bu mesaj " + "çok ".repeat(40) + "tarafından silindi"))
    }
}
