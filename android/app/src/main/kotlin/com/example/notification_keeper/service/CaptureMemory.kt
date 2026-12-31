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
 * It is also what shows that a message was deleted: a chat posted again without
 * a message it had before ([takenBack]), or with a notice in its place
 * ([replacedBy]). And that one was edited: posted again with another text in its
 * place ([edited]).
 *
 * Only the latest post of each notification is remembered, and only for the
 * [capacity] most recently seen notifications, so this stays small. It is plain
 * Kotlin so it can be tested without a phone; the listener saves [encode] with
 * the app's settings, because a phone that stops the app also wipes its memory.
 */
class CaptureMemory(private val capacity: Int = DEFAULT_CAPACITY) {

    /** The latest post taken from one notification. */
    private class Post(
        /** What it held, in the order it came in: a chat's oldest first. */
        val ids: Set<String>,
        /** When Android posted it; 0 when that is not known, as after a restart. */
        val time: Long,
        /** Not seen going away since. */
        var showing: Boolean = time > 0,
        /** When each of [ids] was first there, as far as that is known. */
        val since: Map<String, Shown> = emptyMap(),
        /** What the archive has some of [ids] as (see [remember]). */
        val keptAs: Map<String, String> = emptyMap(),
    ) {
        /** Whether [now] can be what [was] became, with another time (see [edited]). */
        fun canBecome(was: Message, now: Message): Boolean {
            val sent = was.moment.time
            val reached = now.moment.time
            if (sent <= 0 || reached <= sent || reached > time) return false
            val shown = since[was.id]
            return shown != null && reached in shown.time - NOTICE_MS..shown.time ||
                shown?.isExact != true && reached - sent <= NOTICE_MS
        }
    }

    /**
     * The post that had a message first. That is when its app first showed it if
     * it was the newest one there ([isExact]). Any other may have been in a post
     * that Android did not pass on.
     */
    private class Shown(val time: Long, val isExact: Boolean)

    private val seen = object : LinkedHashMap<String, Post>(16, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, Post>?) = size > capacity
    }

    /** Whether [id] was in the latest post of notification [key]. */
    fun has(key: String, id: String): Boolean = seen[key]?.ids?.contains(id) == true

    /**
     * Whether notification [key] was posted again after [postTime] and that post
     * was taken already. Posts are worked through side by side, so an older one
     * can come in second, and compared with the newer one it would seem that
     * messages were deleted. A time that lies ahead of [now] is from before the
     * clock was set back, and says nothing.
     */
    fun isOutdated(key: String, postTime: Long, now: Long): Boolean {
        val latest = seen[key]?.time ?: return false
        return latest > postTime && latest <= now
    }

    /**
     * What notification [key] held as posted at [postTime], in order, without
     * its pictures. Empty unless that is the latest post taken from it: what an
     * earlier or a later one held says nothing about this one.
     */
    fun held(key: String, postTime: Long): List<String> =
        seen[key]?.takeIf { it.time == postTime }?.ids.orEmpty().filter { Moment.of(it) != null }

    /** Notification [key], as posted at [postTime], is no longer showing. */
    fun removed(key: String, postTime: Long) {
        seen[key]?.let { if (it.time <= postTime) it.showing = false }
    }

    /** Whether anything is remembered of notification [key]. */
    fun knows(key: String): Boolean = seen.containsKey(key)

    /** The [ids] that were not in the latest post of notification [key], in order. */
    fun unseen(key: String, ids: List<String>): List<String> {
        val before = seen[key]?.ids ?: return ids.distinct()
        return ids.filter { it !in before }.distinct()
    }

    /**
     * What each edited message in [ids] was before, now that notification [key]
     * was posted again with them: its new id, and its old one.
     *
     * An edited message keeps its place, between the same two messages. Most apps
     * leave its time alone too. Signal does not: there it becomes the moment the
     * first version reached the phone. That is later than when it was sent, and
     * just before the post that first showed it. A message that was only late has
     * the time it was sent, which can be anywhere before that.
     *
     * Only while the notification never went away: after that, what comes next is
     * a new one.
     */
    fun edited(key: String, ids: List<String>): Map<String, String> {
        val post = seen[key]?.takeIf { it.showing || it.time == 0L } ?: return emptyMap()
        val result = mutableMapOf<String, String>()
        between(post.ids, ids.toSet()).zip(between(ids, post.ids)) { gone, added ->
            for ((time, old) in gone.groupBy { it.moment.time }) {
                val new = added.filter { it.moment.time == time }
                if (time > 0 && old.size == new.size) old.zip(new) { was, now -> result[now.id] = was.id }
            }
            val old = gone.filter { it.id !in result.values }
            val new = added.filter { it.id !in result && old.any { was -> post.canBecome(was, it) } }
            if (old.size == new.size && old.zip(new).all { (was, now) -> post.canBecome(was, now) }) {
                old.zip(new) { was, now -> result[now.id] = was.id }
            }
        }
        return result
    }

    private class Message(val id: String, val moment: Moment)

    /**
     * The chat messages of [ids] that are not in [others], split up by those that
     * are: what stands before the first of them, between it and the next one, and
     * so on. The same part of two posts is the same place in the chat.
     */
    private fun between(ids: Collection<String>, others: Set<String>): List<List<Message>> {
        val parts = mutableListOf(mutableListOf<Message>())
        for (id in ids) {
            val moment = Moment.of(id)?.takeIf { it.isChat } ?: continue
            if (id in others) parts += mutableListOf<Message>() else parts.last() += Message(id, moment)
        }
        return parts
    }

    /**
     * The messages of notification [key]'s latest post that were deleted by the
     * time it was posted again with [ids].
     *
     * An app that deletes a message posts the chat again without it. Messages
     * also leave a chat for innocent reasons, but always from the top: read on
     * another device, or pushed out as the list grows. So a message only counts
     * when an older one is still there. One that came back with another text was
     * [edited], and one that came back with the same text at another moment
     * belongs to an app that stamps its messages on every post. Of several that
     * look the same - the photos of an album - it takes all of them to be gone,
     * or nobody could say which one was deleted.
     *
     * [wiped] is what [ids] with a code in them say without it: that is all that
     * is still known of one that was [reword]ed.
     */
    fun takenBack(key: String, ids: List<String>, wiped: List<Said?> = emptyList()): List<String> {
        val post = seen[key] ?: return emptyList()
        // What was taken as a message of its own before 2.0.6 may be known as a caption now.
        val now = ids.toSet() + ids.filter { it.startsWith(CAPTION) }.map { it.drop(1) }
        val still = now.mapNotNull { Moment.of(it) }
        val added = ids.filter { it !in post.ids }.mapNotNull { Moment.of(it) }
        val edited = edited(key, ids).values.toSet()
        val withoutCode = wiped.mapNotNullTo(mutableSetOf()) { it?.textHash }
        // After a restart, a message that came into the place of another can be
        // an edited one that has a new time (see [edited]), or a new one.
        val unclear = if (post.time > 0) emptySet() else
            between(post.ids, now).zip(between(ids, post.ids)) { gone, new -> if (new.isEmpty()) emptyList() else gone }
                .flatten().mapTo(mutableSetOf()) { it.id }
        var olderStillThere = false
        return post.ids.filter { id ->
            val message = Moment.of(id)
            when {
                message == null || !message.isChat -> false
                id in now || id in edited -> {
                    olderStillThere = true
                    false
                }
                else -> olderStillThere && id !in unclear && still.none { it.looksLike(message) } &&
                    message.textHash !in withoutCode &&
                    added.none { it.time == message.time || it.textHash == message.textHash }
            }
        }
    }

    /**
     * Which message each of the deletion [notices] in [ids] took the place of,
     * now that notification [key] was posted again with [ids]: the one that is
     * gone and had the same moment. Without the notices for which that cannot
     * be told, and those that were there before.
     */
    fun replacedBy(key: String, notices: List<String>, ids: List<String>): Map<String, String> {
        val before = seen[key]?.ids ?: return emptyMap()
        val now = ids.toSet()
        val still = now.mapNotNull { Moment.of(it) }
        val gone = before.filter { old ->
            val was = Moment.of(old)
            was != null && old !in now && still.none { it.looksLike(was) }
        }
        val result = mutableMapOf<String, String>()
        notices.filter { it !in before }.groupBy { Moment.of(it)?.time }.forEach { (time, atMoment) ->
            val replaced = gone.filter { Moment.of(it)?.time == time }
            if (time != null && replaced.size == atMoment.size) result += atMoment.zip(replaced)
        }
        return result
    }

    /**
     * The message that the deletion notice [id] probably stands for, although it
     * has a moment of its own: the only one that is gone since the latest post,
     * under the same title, while the notification never went away. Once it has
     * gone away, what comes next is a new notification, and a line that reads
     * like a notice may be what somebody wrote.
     */
    fun probablyReplacedBy(key: String, id: String, ids: List<String>): String? {
        val post = seen[key]?.takeIf { it.showing && id !in it.ids } ?: return null
        val notice = Moment.of(id) ?: return null
        val now = ids.toSet()
        return post.ids.filter { old ->
            val was = Moment.of(old)
            was != null && old !in now && was.titleHash == notice.titleHash
        }.singleOrNull()
    }

    /**
     * Whether the latest post of notification [key] said what [id] says, and had
     * no picture: then a picture that comes with [id] is the one it was still
     * waiting for, and not another event reported in the same words.
     */
    fun lackedPicture(key: String, id: String): Boolean {
        val now = Moment.of(id) ?: return false
        val before = seen[key]?.ids ?: return false
        return before.none { it.startsWith(PICTURE) } && before.mapNotNull { Moment.of(it) }
            .any { it.titleHash == now.titleHash && it.textHash == now.textHash }
    }

    /**
     * Remembers [ids] as what notification [key] held when posted at [postTime],
     * and [keep] of what it held before. An edit that was not saved is in
     * [unsaved], with what its message was before: that is what the archive still
     * has (see [keptAs]). Returns whether that changed anything worth saving.
     */
    fun remember(
        key: String,
        ids: Collection<String>,
        postTime: Long = 0,
        keep: Int = 0,
        unsaved: Map<String, String> = emptyMap(),
    ): Boolean {
        val before = seen[key]
        val latest = ids.toSet() + before?.ids.orEmpty().take(keep)
        val newest = ids.lastOrNull { Moment.of(it) != null }
        val since = if (postTime <= 0) emptyMap() else
            latest.associateWith { before?.since?.get(it) ?: Shown(postTime, isExact = it == newest) }
        val kept = latest.mapNotNull { id ->
            val row = unsaved[id]?.let { before?.keptAs?.get(it) ?: it } ?: before?.keptAs?.get(id)
            row?.let { id to it }
        }.toMap()
        seen[key] = Post(latest, postTime, since = since, keptAs = kept)
        return latest != before?.ids
    }

    /** What the archive has message [id] of notification [key] as: usually just that. */
    fun keptAs(key: String, id: String): String = seen[key]?.keptAs?.get(id) ?: id

    /**
     * Forgets that [id] was taken from notification [key], so that the next post
     * gives it once more. Returns whether it was remembered.
     */
    fun forget(key: String, id: String): Boolean {
        val post = seen[key]?.takeIf { id in it.ids } ?: return false
        seen[key] = Post(post.ids - id, post.time, post.showing, post.since, post.keptAs)
        return true
    }

    fun encode(): String =
        seen.entries.joinToString(ENTRY) { (key, post) -> key + FIELD + post.ids.joinToString(ITEM) }

    /** What a message or a notification says, the way an id has it. */
    class Said(val titleHash: Int, val textHash: Int)

    /**
     * Has [change] say what to remember some messages of each notification by from
     * now on, instead of what they said when they came (see [CodeTraces]). Returns
     * whether there were any.
     */
    fun reword(change: (key: String, said: List<Moment>) -> Map<Moment, Said>): Boolean {
        var changed = false
        for (entry in seen.entries) {
            val post = entry.value
            val messages = (post.ids + post.keptAs.values).map { it.trimStart(PICTURE, CAPTION) }.distinct()
                .mapNotNull { id -> Moment.of(id)?.let { Message(id, it) } }
            val changes = change(entry.key, messages.map { it.moment })
            if (changes.isEmpty()) continue
            val names = mutableMapOf<String, String>()
            val taken = messages.filter { it.moment !in changes }.mapTo(mutableSetOf()) { it.id }
            for (message in messages) {
                val said = changes[message.moment] ?: continue
                names[message.id] = reworded(message.id, said, taken).also { taken += it }
            }
            fun now(id: String): String {
                val message = id.trimStart(PICTURE, CAPTION)
                return id.dropLast(message.length) + (names[message] ?: message)
            }
            entry.setValue(
                Post(
                    post.ids.mapTo(linkedSetOf(), ::now), post.time, post.showing,
                    post.since.mapKeys { now(it.key) },
                    post.keptAs.entries.associate { now(it.key) to now(it.value) },
                )
            )
            changed = true
        }
        return changed
    }

    /**
     * [ids], those of notification [key] as it is posted now, by the names they are
     * remembered by: one that was [reword]ed is no other message. [wiped] is what
     * each would say then, or null when that is no different.
     */
    fun known(key: String, ids: List<String>, wiped: List<Said?>): List<String> {
        val before = seen[key]?.ids ?: return ids
        val taken = ids.filterTo(mutableSetOf()) { it in before }
        return ids.zip(wiped) { id, said ->
            if (id in before || said == null) id
            else reworded(id, said, taken).takeIf { it in before }?.also { taken += it } ?: id
        }
    }

    /** The parts of a [messageId] or [plainId]. */
    class Moment private constructor(
        val time: Long,
        val titleHash: Int?,
        val textHash: Int,
        /** Its place among the messages of the same moment and text, from 1. */
        val nth: Int,
    ) {
        /** One message of a chat, rather than a whole notification. */
        val isChat: Boolean get() = titleHash == null

        fun looksLike(other: Moment): Boolean =
            time == other.time && titleHash == other.titleHash && textHash == other.textHash

        companion object {
            /** Null for any other id, such as a [pictureId]. */
            fun of(id: String): Moment? {
                val nth = id.substringAfter(NTH, "1").toIntOrNull() ?: return null
                val parts = id.substringBefore(NTH).drop(1).split(':')
                val time = parts.first().toLongOrNull() ?: return null
                return when {
                    id.startsWith(MESSAGE) && parts.size == 2 ->
                        parts[1].toIntOrNull()?.let { Moment(time, null, it, nth) }
                    id.startsWith(PLAIN) && parts.size == 3 -> {
                        val title = parts[1].toIntOrNull() ?: return null
                        parts[2].toIntOrNull()?.let { Moment(time, title, it, nth) }
                    }
                    else -> null
                }
            }
        }
    }

    companion object {
        const val DEFAULT_CAPACITY = 300

        private const val ENTRY = "\n"
        private const val FIELD = "\u0002"
        private const val ITEM = "\u0001"

        private const val MESSAGE = 'm'
        private const val PLAIN = 'p'
        private const val PICTURE = 'i'
        private const val CAPTION = 'c'
        private const val NTH = '#'

        /** How long an app takes at most to show a message that reached the phone. */
        private const val NOTICE_MS = 60_000L

        private const val DAY_MS = 86_400_000L
        private val DIGITS = Regex("\\d+")

        /** Reads back [encode]. Anything unreadable is skipped, never fatal. */
        fun decode(text: String?, capacity: Int = DEFAULT_CAPACITY): CaptureMemory {
            val memory = CaptureMemory(capacity)
            text?.split(ENTRY)?.forEach { line ->
                val parts = line.split(FIELD, limit = 2)
                if (parts.size == 2 && parts[0].isNotEmpty()) {
                    memory.remember(parts[0], if (parts[1].isEmpty()) emptyList() else parts[1].split(ITEM))
                }
            }
            return memory
        }

        /**
         * A chat message: its own time and its text. Chat apps keep time in
         * whole seconds, so the photos of an album have both in common: [nth]
         * tells those apart.
         */
        fun messageId(time: Long, text: String?, nth: Int = 1): String =
            "$MESSAGE$time:${text.hashCode()}" + if (nth > 1) "$NTH$nth" else ""

        /** Any other notification: when it was posted, and what it said. */
        fun plainId(postTime: Long, title: String?, text: String?): String =
            "$PLAIN$postTime:${title.hashCode()}:${text.hashCode()}"

        /**
         * A notification with a progress bar: the day and its wording, without
         * the numbers in it. It is posted again for every percent, and what it
         * says is worth keeping once a day, not a hundred times.
         */
        fun progressId(postTime: Long, title: String?, text: String?): String =
            plainId(postTime / DAY_MS, title?.replace(DIGITS, ""), text?.replace(DIGITS, ""))

        /** [id] with what it [said] replaced, and with the first place among its like that is not [taken]. */
        fun reworded(id: String, said: Said, taken: Set<String> = emptySet()): String {
            val message = id.trimStart(PICTURE, CAPTION)
            val moment = Moment.of(message) ?: return id
            val name = id.dropLast(message.length) +
                if (moment.isChat) "$MESSAGE${moment.time}:${said.textHash}"
                else "$PLAIN${moment.time}:${said.titleHash}:${said.textHash}"
            return generateSequence(1) { it + 1 }.map { if (it > 1) "$name$NTH$it" else name }.first { it !in taken }
        }

        /**
         * The picture of [id]. Remembered on its own, because apps post a photo
         * message first and add the photo once it has loaded - and so that a
         * photo the user deleted is not taken again.
         */
        fun pictureId(id: String): String = "$PICTURE$id"

        /**
         * [messageId], when it only repeats what the picture before it says
         * already: part of that message, not one of its own.
         */
        fun captionId(messageId: String): String = "$CAPTION$messageId"
    }
}
