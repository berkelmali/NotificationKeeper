package com.example.notification_keeper.worker

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class CodeShredderTest {
    private fun redact(s: String?) = CodeShredder.redact(s)

    @Test
    fun `a code in one piece loses every digit`() {
        assertEquals("Doğrulama kodunuz ••••••", redact("Doğrulama kodunuz 731905"))
        assertEquals("Code: ••••", redact("Code: 4829"))
        assertEquals("••••••••", redact("12345678"))
    }

    @Test
    fun `a code split in two loses its digits but keeps its gap`() {
        assertEquals("Kodunuz: ••• •••", redact("Kodunuz: 482 913"))
        assertEquals("Kodunuz: •••-•••", redact("Kodunuz: 482-913"))
    }

    @Test
    fun `a longer number is not read as a split code`() {
        // An SMS sender in the title: only its 4-digit run goes, as before -
        // not "•••-•••1".
        assertEquals("555-••••", redact("555-0501"))
    }

    @Test
    fun `short numbers that cannot be a code stay`() {
        assertEquals("Saat 14 ile 16 arası, 3 paket", redact("Saat 14 ile 16 arası, 3 paket"))
    }

    @Test
    fun `nothing to shred is nothing`() {
        assertNull(redact(null))
        assertEquals("", redact(""))
    }
}
