package com.example.notification_keeper.service

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class TextClipTest {
    private val family = "\uD83D\uDC68\u200D\uD83D\uDC69\u200D\uD83D\uDC67\u200D\uD83D\uDC66" // 👨‍👩‍👧‍👦
    private val turkey = "\uD83C\uDDF9\uD83C\uDDF7" // 🇹🇷
    private val wave = "\uD83D\uDC4B\uD83C\uDFFD" // 👋🏽
    private val heart = "\u2764\uFE0F" // ❤️
    private val keycap = "1\uFE0F\u20E3" // 1️⃣
    private val scotland = "\uD83C\uDFF4" + // 🏴󠁧󠁢󠁳󠁣󠁴󠁿
        "\uDB40\uDC67\uDB40\uDC62\uDB40\uDC73\uDB40\uDC63\uDB40\uDC74\uDB40\uDC7F"

    @Test
    fun `text that fits is left alone`() {
        assertEquals("Merhaba", TextClip.clip("Merhaba", 60))
        assertEquals("Merhaba", TextClip.clip("Merhaba", 7))
        assertEquals("", TextClip.clip("", 60))
    }

    @Test
    fun `text that does not fit ends in an ellipsis`() {
        assertEquals("Merh…", TextClip.clip("Merhaba", 5))
        assertEquals("Akşam…", TextClip.clip("Akşam sekizde", 7))
    }

    @Test
    fun `an emoji is kept whole or left out, wherever the limit falls`() {
        for (emoji in listOf("\uD83D\uDE00", family, turkey, wave, heart, keycap, scotland, "e\u0301")) {
            val text = "ab" + emoji + "cd"
            for (max in 1..text.length + 1) {
                val clipped = TextClip.clip(text, max)
                assertTrue("$max: $clipped", clipped.length <= max)
                val kept = clipped.removeSuffix("…")
                assertTrue(
                    "$max: '$kept' cuts '$emoji' in half",
                    kept in listOf("", "a", "ab", "ab$emoji", "ab${emoji}c", text)
                )
            }
        }
    }

    @Test
    fun `flags are cut between flags, never into another country`() {
        // 🇹🇷🇹🇷🇹🇷: cut after an odd letter, the rest would read as 🇷🇹.
        val flags = turkey.repeat(3)
        for (max in 1..flags.length) {
            val kept = TextClip.clip(flags, max).removeSuffix("…")
            assertEquals("$max", 0, kept.length % turkey.length)
        }
    }
}
