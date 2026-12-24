package com.example.notification_keeper.bridge

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class EnvelopeTest {
    private val key = MemoryVault.key(ByteArray(32) { it.toByte() })
    private val text = """{"title":"Banka","text":"Doğrulama kodunuz: 482913 👋"}"""

    @Test
    fun `what is sealed comes out as it was`() {
        for (length in listOf(0, 1, 255, 256, 257, 5000)) {
            val text = "ş".repeat(length)
            assertEquals(text, Envelope.open(key, "pair", "id", Envelope.seal(key, "pair", "id", text)))
        }
        // An end that looks like the filling.
        val odd = "a\u0080\u0000\u0000"
        assertEquals(odd, Envelope.open(key, "pair", "id", Envelope.seal(key, "pair", "id", odd)))
    }

    @Test
    fun `nothing of it can be read, and no two are alike`() {
        val one = Envelope.seal(key, "pair", "id", text)
        assertNotEquals(one, Envelope.seal(key, "pair", "id", text))
        assertFalse(String(Envelope.decode(one.substringAfter('.')), Charsets.ISO_8859_1).contains("482913"))
    }

    @Test
    fun `its size does not tell a code from another message`() {
        assertEquals(Envelope.seal(key, "p", "i", "482913").length, Envelope.seal(key, "p", "i", "Akşam yemeğe geliyor musun?").length)
    }

    @Test
    fun `it opens only for its pair, its id and its key`() {
        val sealed = Envelope.seal(key, "pair", "id", text)
        assertNull(Envelope.open(key, "other", "id", sealed))
        assertNull(Envelope.open(key, "pair", "other", sealed))
        assertNull(Envelope.open(MemoryVault.key(ByteArray(32)), "pair", "id", sealed))
    }

    @Test
    fun `a changed or broken one does not open`() {
        val sealed = Envelope.seal(key, "pair", "id", text)
        val bytes = Envelope.decode(sealed.substringAfter('.'))
        for (at in listOf(0, 12, bytes.size - 1)) {
            val changed = bytes.copyOf().also { it[at] = (it[at].toInt() xor 1).toByte() }
            assertNull(Envelope.open(key, "pair", "id", "1.${Envelope.encode(changed)}"))
        }
        for (broken in listOf("", "1.", "1.????", "1.AAAA", "2" + sealed.drop(1), sealed.dropLast(8), text)) {
            assertNull(broken, Envelope.open(key, "pair", "id", broken))
        }
    }
}
