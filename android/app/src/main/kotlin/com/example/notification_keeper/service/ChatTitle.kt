package com.example.notification_keeper.service

/**
 * What a chat message's row in the archive is called.
 *
 * Android titles a group chat's notification "Family: Ayşe" after whoever wrote
 * last, although it carries other people's messages too, and WhatsApp puts the
 * unread count in the middle: "Family (3 messages): Ayşe". Kept as they are,
 * the messages of one group would be filed under the wrong names and as many
 * chats as there are people and counts.
 */
object ChatTitle {
    /**
     * How "message" begins in the languages chat apps are used in. Only a number
     * with this word is a count: what is cut off here is gone from the archive,
     * and "Veliler (2. sınıf)" and "Veliler (3. sınıf)" are two groups.
     *
     * conversation.dart has the same list, for rows kept before 2.0.6.
     */
    private const val MESSAGE =
        "messag|mesaj|ileti(?!\\p{L})|nachricht|mensaj|mensag|missatg|bericht|meddeland|melding|" +
            "besked|viest|wiadomo|zpráv|správ|üzenet|pesan|mesej|tin nhắn|сообщ|повідомл|" +
            "μηνύμα|رسا|پیام|הודע|संदेश|ข้อความ|メッセージ|消息|訊息|讯息|메시지"

    /** "(3 messages)", "(2 yeni mesaj)", at the end or before a sender's name. */
    private val COUNT = Regex("\\s*\\(\\p{Nd}+[^()]*(?:$MESSAGE)[^()]*\\)(?=\\s*$|:\\s)", RegexOption.IGNORE_CASE)

    /** "(3)", which is how Telegram writes it on Android 8 and older. */
    private val BARE_COUNT = Regex("\\s*\\(\\d{1,3}\\)\\s*$")

    /** Invisible marks Android wraps around names written right to left. */
    private val DIRECTION_MARKS = Regex("[\\u200E\\u200F\\u202A-\\u202E\\u2066-\\u2069]")

    /** [title] without an unread count; null when nothing is left. */
    fun withoutCount(title: CharSequence?): String? =
        title?.toString()
            ?.replace(DIRECTION_MARKS, "")
            ?.replace(COUNT, "")
            ?.trim()
            ?.takeIf { it.isNotEmpty() }

    /**
     * The conversation's own name; null when there is none. [bareCounts]: this
     * phone's chat apps may write the unread count as a number alone. Anywhere
     * else "Aile (2)" is what the group is called.
     */
    fun conversation(title: CharSequence?, bareCounts: Boolean): String? {
        val name = withoutCount(title) ?: return null
        return if (bareCounts) name.replace(BARE_COUNT, "").takeIf { it.isNotEmpty() } else name
    }

    /**
     * The title for a message [sender] wrote in [conversation]. Without a named
     * conversation it is a chat with one person, and the notification's own
     * [title] is that person's name.
     */
    fun of(title: String?, conversation: String?, sender: String?): String? = when {
        conversation == null -> withoutCount(title) ?: title
        sender == null || sender == conversation -> conversation
        else -> "$conversation: $sender"
    }

    /** Whether a row with this [title] belongs to [chat], whoever wrote it. */
    fun isIn(title: String?, chat: String?): Boolean {
        val name = withoutCount(title)
        return name == chat || name != null && chat != null && name.startsWith("$chat: ")
    }
}
