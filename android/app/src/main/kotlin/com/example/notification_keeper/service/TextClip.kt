package com.example.notification_keeper.service

/**
 * Shortens text without cutting a character in half.
 *
 * What a person sees as one emoji can be many chars: a flag is two regional
 * letters, a family is people held together by invisible joiners, a waving hand
 * may carry a skin tone. Cut in the middle, it turns into a box or into
 * somebody else. Java's BreakIterator only knows this from version 20 on, and
 * on a phone it depends on the Android version, so the rules that matter are
 * written out here.
 */
object TextClip {
    private const val ZERO_WIDTH_JOINER = 0x200D
    private val VARIATION_SELECTORS = 0xFE00..0xFE0F
    private val SKIN_TONES = 0x1F3FB..0x1F3FF
    private val REGIONAL_LETTERS = 0x1F1E6..0x1F1FF

    /** Spells out the flags of Scotland, Wales and England, invisibly. */
    private val TAGS = 0xE0020..0xE007F

    /** [text] if it fits in [max] chars, or its longest whole-character start and "…". */
    fun clip(text: String, max: Int): String {
        if (text.length <= max) return text
        var end = (max - 1).coerceAtLeast(0)
        while (end > 0 && !isBoundary(text, end)) end--
        return text.substring(0, end).trimEnd() + "…"
    }

    /** Whether [text] can be cut right before [index]. */
    private fun isBoundary(text: String, index: Int): Boolean {
        if (Character.isLowSurrogate(text[index]) && Character.isHighSurrogate(text[index - 1])) return false
        val next = text.codePointAt(index)
        if (belongsToPrevious(next)) return false
        val previous = text.codePointBefore(index)
        if (previous == ZERO_WIDTH_JOINER) return false
        if (next in REGIONAL_LETTERS && previous in REGIONAL_LETTERS) {
            // Regional letters pair up from the left: only cut between pairs.
            var letters = 0
            var i = index
            while (i > 0) {
                val letter = text.codePointBefore(i)
                if (letter !in REGIONAL_LETTERS) break
                letters++
                i -= Character.charCount(letter)
            }
            return letters % 2 == 0
        }
        return true
    }

    private fun belongsToPrevious(codePoint: Int): Boolean =
        codePoint == ZERO_WIDTH_JOINER ||
            codePoint in VARIATION_SELECTORS ||
            codePoint in SKIN_TONES ||
            codePoint in TAGS ||
            when (Character.getType(codePoint).toByte()) {
                // Accents written on their own, and the box around a keycap (1️⃣).
                Character.NON_SPACING_MARK,
                Character.ENCLOSING_MARK,
                Character.COMBINING_SPACING_MARK -> true
                else -> false
            }
}
