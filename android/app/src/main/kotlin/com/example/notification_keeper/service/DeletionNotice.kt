package com.example.notification_keeper.service

/**
 * The line a messaging app shows in place of a message its sender deleted:
 * "This message was deleted" and "Bu mesaj silindi" in WhatsApp, "Bu ileti
 * silindi." in Signal.
 *
 * The whole message has to be that line - "Bu mesaj silindi mi?" is somebody
 * asking. Anybody can still type it, so a match is only a hint: the listener
 * acts on it when it can tell which message is gone, and otherwise keeps the
 * line like any other message.
 */
object DeletionNotice {
    private val NOTICE = Regex(
        "(this )?message (was )?deleted( by .+)?" +
            "|bu (mesaj|ileti),?( .+ tarafindan)? silindi" +
            "|mesaj silindi"
    )

    /** Longer than any of these lines, even with a group admin's name in it. */
    private const val MAX_LENGTH = 120

    fun matches(text: String?): Boolean {
        if (text.isNullOrBlank() || text.length > MAX_LENGTH) return false
        // Without the "no entry" sign in front or the full stop at the end.
        val line = TextFolding.fold(text).trim { !it.isLetterOrDigit() }
        return NOTICE.matches(line)
    }
}
