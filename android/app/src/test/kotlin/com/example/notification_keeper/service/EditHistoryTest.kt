package com.example.notification_keeper.service

import com.example.notification_keeper.worker.CodeShredder
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class EditHistoryTest {
    @Test
    fun `what a message said is kept, the first text first`() {
        val once = EditHistory.add(null, "Yedide")
        assertEquals(listOf("Yedide"), EditHistory.texts(once))
        assertEquals(listOf("Yedide", "Sekizde\nkapıda"), EditHistory.texts(EditHistory.add(once, "Sekizde\nkapıda")))
    }

    @Test
    fun `a message that never changed has no history`() {
        assertEquals(emptyList<String>(), EditHistory.texts(null))
        // A photo that got its caption later said nothing before.
        assertNull(EditHistory.add(null, null))
        assertNull(EditHistory.add(null, " "))
    }

    @Test
    fun `a text cannot be taken for two`() {
        val stored = EditHistory.add(null, "bir${EditHistory.SEPARATOR}iki")
        assertEquals(listOf("bir iki"), EditHistory.texts(stored))
    }

    @Test
    fun `of an answer a bot writes by editing it, the first and the latest texts stay`() {
        var stored: String? = null
        for (i in 1..100) stored = EditHistory.add(stored, "$i " + "x".repeat(1_000))
        val texts = EditHistory.texts(stored)
        assertTrue(stored!!.length <= 50_000)
        assertEquals("1", texts.first().substringBefore(' '))
        assertEquals("100", texts.last().substringBefore(' '))
        assertEquals("99", texts[texts.size - 2].substringBefore(' '))
    }

    @Test
    fun `a shredded code is gone from what the message said before, too`() {
        val stored = EditHistory.add(EditHistory.add(null, "Kodunuz 482913"), "Kodunuz 482 914")
        assertEquals(listOf("Kodunuz ••••••", "Kodunuz ••• •••"), EditHistory.texts(CodeShredder.redact(stored)))
    }
}
