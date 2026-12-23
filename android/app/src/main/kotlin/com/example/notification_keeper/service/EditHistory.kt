package com.example.notification_keeper.service

/**
 * What a message said before its sender edited it: every earlier text, the
 * first one first, in one column of its row (NotificationEntity.earlierText).
 *
 * notification_model.dart reads it back.
 */
object EditHistory {
    /** Unicode's "record separator". Not a character anybody can type. */
    const val SEPARATOR = '\u001E'

    /** Some bots write a long answer by editing it, dozens of times. */
    private const val MAX_LENGTH = 50_000

    fun texts(stored: String?): List<String> = stored?.split(SEPARATOR).orEmpty()

    /**
     * [stored] with [text] added, which is what the message said until now. When
     * it gets too long, the texts after the first one go, the oldest of them first:
     * the original and the latest ones stay.
     */
    fun add(stored: String?, text: String?): String? {
        if (text.isNullOrBlank()) return stored
        val all = (texts(stored) + text.replace(SEPARATOR, ' ')).toMutableList()
        while (all.size > 2 && all.sumOf { it.length + 1 } > MAX_LENGTH) all.removeAt(1)
        return all.joinToString(SEPARATOR.toString())
    }
}
