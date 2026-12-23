package com.example.notification_keeper.service

import org.junit.Assert.assertEquals
import org.junit.Test
import java.io.File

/**
 * Codes in messages as senders write them, and numbers that are none. The
 * parcels and payments among the same samples are read by
 * message_samples_test.dart.
 */
class MessageSamplesTest {
    @Test
    fun `codes, and what only looks like one`() {
        val samples = File("../../test/fixtures/messages.tsv").readLines()
            .filter { !it.startsWith("#") }.map { it.split("\t") }.filter { it[0] == "code" }
        val wrong = samples.mapNotNull { (_, title, text, answer) ->
            val found = CodeExtractor.extract(title, text) ?: "-"
            if (found == answer) null else "$title: $text\n    is $answer, found $found"
        }
        assertEquals("${wrong.size} of ${samples.size}", "", wrong.joinToString("\n"))
    }
}
