package com.example.notification_keeper.service

/**
 * What the listener has already taken from each notification, by notification
 * key, so nothing is taken twice:
 *
 *  - A chat notification comes back with the chat's recent messages every time
 *    one arrives. After a burst, or a stretch when Android was not delivering,
 *    those messages are the only place the earlier ones still are, so each one
 *    is taken, once, by its own time and text.
 *  - A message the user deleted from the archive is not brought back by the
 *    next re-post, or by the catch-up when the listener connects again.
 *
 * Only the latest post of each notification is remembered, and only for the
 * [capacity] most recently seen notifications, so this stays small. It is plain
 * Kotlin so it can be tested without a phone; the listener saves [encode] with
 * the app's settings, because a phone that stops the app also wipes its memory.
 */
class CaptureMemory(private val capacity: Int = DEFAULT_CAPACITY) {

    private val seen = object : LinkedHashMap<String, Set<String>>(16, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, Set<String>>?) =
            size > capacity
    }

    /** Whether [id] was in the latest post of notification [key]. */
    fun has(key: String, id: String): Boolean = seen[key]?.contains(id) == true

    /** The [ids] that were not in the latest post of notification [key], in order. */
    fun unseen(key: String, ids: List<String>): List<String> {
        val before = seen[key] ?: return ids.distinct()
        return ids.filter { it !in before }.distinct()
    }

    /** Remembers [ids] as notification [key]'s latest post. Returns whether that changed anything. */
    fun remember(key: String, ids: Collection<String>): Boolean {
        val latest = ids.toSet()
        if (seen[key] == latest) return false
        seen[key] = latest
        return true
    }

    fun encode(): String =
        seen.entries.joinToString(ENTRY) { (key, ids) -> key + FIELD + ids.joinToString(ITEM) }

    companion object {
        const val DEFAULT_CAPACITY = 300

        private const val ENTRY = "\n"
        private const val FIELD = "\u0002"
        private const val ITEM = "\u0001"

        /** Reads back [encode]. Anything unreadable is skipped, never fatal. */
        fun decode(text: String?, capacity: Int = DEFAULT_CAPACITY): CaptureMemory {
            val memory = CaptureMemory(capacity)
            text?.split(ENTRY)?.forEach { line ->
                val parts = line.split(FIELD, limit = 2)
                if (parts.size == 2 && parts[0].isNotEmpty()) {
                    memory.seen[parts[0]] = if (parts[1].isEmpty()) emptySet() else parts[1].split(ITEM).toSet()
                }
            }
            return memory
        }

        /** A chat message: its own time and its text. */
        fun messageId(time: Long, text: String?): String = "m$time:${text.hashCode()}"

        /** Any other notification: when it was posted, and what it said. */
        fun plainId(postTime: Long, title: String?, text: String?): String =
            "p$postTime:${title.hashCode()}:${text.hashCode()}"
    }
}
