package com.example.notification_keeper.service

import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.worker.CodeShredder

/**
 * Finds a message in the archive, among the rows its app has at the message's
 * own moment (oldest row first).
 *
 * The moment and the text are not enough. Chat apps keep time in whole seconds,
 * so the photos of an album have both in common, and so has a text forwarded to
 * two groups at once. Taken for one message, all but the first would be lost. So
 * a message is also told by its chat, and by its place among those that look
 * the same.
 */
object ArchiveMatch {
    /** The text of a photo or sticker sent without one: a camera emoji, as chat apps write it. */
    const val PICTURE_TEXT = "\uD83D\uDCF7"

    /** The row with [text] in [chat], the [nth] one that says so. */
    fun find(rows: List<NotificationEntity>, chat: String?, text: String?, nth: Int = 1): NotificationEntity? =
        rows.filter { isIn(it, chat) && says(it, text) }.getOrNull(nth - 1)

    /**
     * The row of what [CaptureMemory] remembers as [moment], which has the text
     * only as a number. A shredded code no longer has the text that number was
     * made of, so its row has to be the only one.
     */
    fun find(rows: List<NotificationEntity>, chat: String?, moment: CaptureMemory.Moment): NotificationEntity? =
        rows.filter { isIn(it, chat) && (it.content.hashCode() == moment.textHash || says(it, moment)) }
            .getOrNull(moment.nth - 1)
            ?: rows.singleOrNull { it.codeShredded && isIn(it, chat) }

    /** The rows in [chat] that were kept without their text (see [TitleOnly]): only their place tells them apart. */
    fun textless(rows: List<NotificationEntity>, chat: String?): List<NotificationEntity> =
        rows.filter { it.content == null && isIn(it, chat) }

    /**
     * Whether [text] is what [photoText] says already, after nothing but the
     * mark an app puts first: a picture frame and "Nice!", then "Nice!".
     */
    fun repeatsCaption(photoText: String?, text: String?): Boolean {
        if (photoText == null || text.isNullOrBlank() || !photoText.endsWith(text)) return false
        return photoText.dropLast(text.length).none { it.isLetterOrDigit() }
    }

    private fun isIn(row: NotificationEntity, chat: String?): Boolean =
        ChatTitle.isIn(row.title, chat) || row.codeShredded && ChatTitle.isIn(row.title, CodeShredder.redact(chat))

    /** Also what the message said before it was edited: an older post can come in late. */
    private fun says(row: NotificationEntity, text: String?): Boolean =
        row.content == text ||
            text == PICTURE_TEXT && row.content.isNullOrBlank() ||
            row.codeShredded && row.content == CodeShredder.redact(text) ||
            EditHistory.texts(row.earlierText).any { it == text || row.codeShredded && it == CodeShredder.redact(text) }

    /**
     * A photo without a word, kept before the photo had loaded, is a row without
     * any text.
     */
    private fun says(row: NotificationEntity, moment: CaptureMemory.Moment): Boolean =
        moment.textHash == PICTURE_TEXT.hashCode() && row.content.isNullOrBlank() ||
            EditHistory.texts(row.earlierText).any { it.hashCode() == moment.textHash }
}
