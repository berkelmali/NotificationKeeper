package com.example.notification_keeper.media

/**
 * Which downloaded file belongs to which message. A chat app names the file
 * after the day it came, not after the message, so this goes by time: the file
 * is written while, or just after, the message arrives.
 *
 * Plain Kotlin, so it is unit-tested without a device.
 */
object MediaMatcher {
    /**
     * A message without its file. It [arrived] on this phone at that moment, or
     * no earlier than [sent] if that is not known. Its sender deleted it at
     * [deleted]: what was written later is not its.
     */
    class Waiting(
        val id: Long,
        val kind: MediaKind,
        val text: String,
        val arrived: Long,
        val sent: Long = arrived,
        val deleted: Long = Long.MAX_VALUE,
    )

    class Found(val id: String, val name: String, val modified: Long, val size: Long = 0)

    /** Small ones are there before the notification is. */
    const val BEFORE_MS = 20_000L

    /** A long video over a slow connection takes its time. */
    const val AFTER_MS = 15 * 60_000L

    /** Messages this close together are one burst: their files come one after another. */
    private const val BURST_MS = 10_000L

    /**
     * The file of each message in [waiting] that has one among [files]. A
     * document says its name in the message. The rest goes by time, files and
     * messages in the same order, so that they are as close together as they can
     * be: a message whose file never came does not take the next one's. Two chats
     * that get a photo at the very same moment can be mixed up, which nothing
     * here can tell; the app says that a file was matched by time.
     */
    fun match(waiting: List<Waiting>, files: List<Found>): Map<Long, Found> {
        val left = files.sortedBy { it.modified }.toMutableList()
        val found = LinkedHashMap<Long, Found>()
        val ordered = waiting.sortedWith(compareBy({ it.arrived }, { it.id }))

        for (message in ordered) {
            if (message.kind != MediaKind.DOCUMENT) continue
            val named = left.firstOrNull { inTime(message, it) && message.text.contains(it.name.substringBeforeLast('.')) }
                ?: continue
            found[message.id] = named
            left -= named
        }
        // A document that is named and not here has not come yet. Stickers come
        // before photos: a photo can be the same type of file.
        for (kinds in listOf(
            setOf(MediaKind.STICKER), setOf(MediaKind.PHOTO), setOf(MediaKind.VIDEO), setOf(MediaKind.VOICE, MediaKind.AUDIO)
        )) {
            for ((message, file) in closest(ordered.filter { it.kind in kinds }, left)) {
                found[message.id] = file
                left -= file
            }
        }
        return found
    }

    /**
     * Pairs [messages] and [files], both in order of time and without crossing,
     * so that as many as possible go together, as close as possible.
     */
    private fun closest(messages: List<Waiting>, files: List<Found>): List<Pair<Waiting, Found>> {
        if (messages.isEmpty() || files.isEmpty()) return emptyList()
        var burst = messages.first()
        val bursts = messages.mapIndexed { i, message ->
            if (i > 0 && message.arrived - messages[i - 1].arrived > BURST_MS) burst = message
            burst
        }
        fun worth(m: Int, f: Int): Long {
            if (!inTime(messages[m], files[f]) || !messages[m].kind.fits(files[f].name)) return 0
            val at = files[f].modified
            return 2 * AFTER_MS - maxOf(bursts[m].sent - at, at - bursts[m].arrived, 0)
        }
        // best[m][f]: what the first m messages and the first f files are worth together.
        val best = Array(messages.size + 1) { LongArray(files.size + 1) }
        for (m in 1..messages.size) for (f in 1..files.size) {
            best[m][f] = maxOf(best[m - 1][f], best[m][f - 1], best[m - 1][f - 1] + worth(m - 1, f - 1))
        }
        val pairs = mutableListOf<Pair<Waiting, Found>>()
        var m = messages.size
        var f = files.size
        while (m > 0 && f > 0) when (best[m][f]) {
            best[m - 1][f] -> m-- // In a burst, the first message gets the first file.
            best[m][f - 1] -> f--
            else -> pairs += messages[--m] to files[--f]
        }
        return pairs
    }

    private fun inTime(message: Waiting, file: Found): Boolean =
        file.modified in minOf(message.sent, message.arrived) - BEFORE_MS..minOf(message.arrived + AFTER_MS, message.deleted)
}
