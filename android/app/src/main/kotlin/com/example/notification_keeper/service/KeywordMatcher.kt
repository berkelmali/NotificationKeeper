package com.example.notification_keeper.service

/**
 * Keyword Radar: whether a notification mentions one of the user's keywords as
 * a whole word.
 *
 * Both sides are folded first ([TextFolding]), so "iade" finds "İADE", "ışık"
 * finds "IŞIK" and "şifre" finds an SMS that wrote "sifre". A word boundary is
 * "no letter or digit right next to it", checked on the folded text - not
 * regex `\b`, which Android (ICU) and the JVM draw differently around
 * non-ASCII letters, so a test on one would say nothing about the other.
 *
 * Plain Kotlin, so it is unit-tested without a device.
 */
object KeywordMatcher {

    /** True when [text] contains any of [keywords] as a whole word. */
    fun matches(text: String?, keywords: Collection<String>): Boolean {
        if (text.isNullOrBlank() || keywords.isEmpty()) return false
        val haystack = TextFolding.fold(text)
        return keywords.any { keyword ->
            val needle = TextFolding.fold(keyword.trim())
            needle.isNotEmpty() && containsWord(haystack, needle)
        }
    }

    private fun containsWord(haystack: String, needle: String): Boolean {
        var from = 0
        while (true) {
            val at = haystack.indexOf(needle, from)
            if (at < 0) return false
            val end = at + needle.length
            val openStart = at == 0 || !haystack[at - 1].isLetterOrDigit()
            val openEnd = end == haystack.length || !haystack[end].isLetterOrDigit()
            if (openStart && openEnd) return true
            from = at + 1
        }
    }
}
