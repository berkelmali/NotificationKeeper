package com.example.notification_keeper.service

import android.app.ActivityManager
import android.content.Context
import android.os.Build
import android.provider.Settings
import org.json.JSONArray
import org.json.JSONObject

/**
 * For how much of the last week Android delivered notifications to this app.
 *
 * Nothing tells an app that it was stopped: it is just gone. So the last moment
 * it was there is written down, and when it is there again, what lies between
 * is an interruption. Since Android 11 the phone also says when the app was
 * stopped; before, it can have been up to a quarter of an hour later than
 * written here, which is how often the app looks (CodeShredWorker).
 *
 * While the phone was off there was nothing to deliver. That time counts neither
 * way.
 */
class ListenerHealth(
    /** When this was first looked at. */
    private val since: Long,
    /** The last moment the app was there, [connected] or not. */
    private var seen: Long,
    /** Which start of the phone that was in. */
    private var boot: Int,
    /** Since when nothing is delivered; null while it is. */
    private var down: Long? = null,
    private val gaps: MutableList<LongRange> = mutableListOf(),
    private val off: MutableList<LongRange> = mutableListOf(),
) {
    val connected get() = down == null

    /** @property upFor of the time there was something to deliver, from 0 to 1. @property gaps the latest first. */
    class Week(val from: Long, val upFor: Double, val gaps: List<LongRange>)

    /**
     * The app is there at [now], and Android delivers or not. [stopped] is when the
     * app was stopped since it was last there, as far as the phone knows.
     */
    fun look(now: Long, boot: Int, delivers: Boolean, stopped: Long? = null) {
        // The clock was put back: what is ahead of it says nothing any more.
        if (now < seen) {
            seen = now
            down = down?.coerceAtMost(now)
        }
        val quietFrom = down ?: stopped?.takeIf { it in seen..now } ?: seen
        if (boot != this.boot) {
            // It was down before the phone went off, and for how long is known.
            down?.let { interrupted(it, seen) }
            off += seen..now
            down = if (delivers) null else now
        } else if (delivers) {
            // Without any sign of it having been stopped, it was there all along.
            if (down != null || stopped != null && stopped in seen..now) interrupted(quietFrom, now)
            down = null
        } else if (down == null) {
            down = quietFrom
        }
        seen = now
        this.boot = boot
        gaps.removeAll { it.last < now - WEEK }
        off.removeAll { it.last < now - WEEK }
        while (gaps.size > MOST) gaps.removeAt(0)
        while (off.size > MOST) off.removeAt(0)
    }

    private fun interrupted(from: Long, to: Long) {
        // An update of the app, or Android starting it again at once.
        if (to - from >= SHORTEST) gaps += from..to
    }

    fun week(now: Long): Week {
        val from = maxOf(since, now - WEEK).coerceAtMost(now)
        val all = gaps + listOfNotNull(down?.let { it..now }?.takeIf { now - it.first >= SHORTEST })
        fun within(spans: List<LongRange>) = spans.sumOf { (minOf(it.last, now) - maxOf(it.first, from)).coerceAtLeast(0) }
        val counted = now - from - within(off)
        val upFor = if (counted <= 0) 1.0 else 1 - (within(all).toDouble() / counted).coerceIn(0.0, 1.0)
        return Week(from, upFor, all.filter { it.last > from }.sortedByDescending { it.first })
    }

    fun toJson(): String {
        fun spans(list: List<LongRange>) = JSONArray(list.map { JSONArray(listOf(it.first, it.last)) })
        return JSONObject().put("since", since).put("seen", seen).put("boot", boot).put("down", down)
            .put("gaps", spans(gaps)).put("off", spans(off)).toString()
    }

    companion object {
        const val WEEK = 7 * 24 * 60 * 60_000L

        /** Anything shorter is no interruption. */
        const val SHORTEST = 60_000L
        private const val MOST = 200

        /** Android delivering is not written down more often than this. */
        private const val WRITE_EVERY = 60_000L
        private const val PREFS = "listener_health"
        private const val LOG = "log"

        private var current: ListenerHealth? = null
        private var written = 0L

        fun fromJson(json: String?): ListenerHealth? = json?.let {
            runCatching {
                val data = JSONObject(it)
                fun spans(name: String) = data.getJSONArray(name).let { list ->
                    MutableList(list.length()) { i -> list.getJSONArray(i).run { getLong(0)..getLong(1) } }
                }
                ListenerHealth(
                    data.getLong("since"), data.getLong("seen"), data.getInt("boot"),
                    if (data.isNull("down")) null else data.getLong("down"), spans("gaps"), spans("off"),
                )
            }.getOrNull()
        }

        /** Notes whether Android [delivers] now. Cheap enough to be asked with every notification. */
        @Synchronized
        fun note(context: Context, delivers: Boolean, now: Long = System.currentTimeMillis()) {
            val known = current
            if (known != null && known.connected == delivers && now - written in 0 until WRITE_EVERY) return
            read(context, delivers, now)
        }

        /** The last week, up to now. */
        @Synchronized
        fun week(context: Context, delivers: Boolean, now: Long = System.currentTimeMillis()): Week =
            read(context, delivers, now).week(now)

        private fun read(context: Context, delivers: Boolean, now: Long): ListenerHealth {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val boot = Settings.Global.getInt(context.contentResolver, Settings.Global.BOOT_COUNT, 0)
            val known = current ?: fromJson(prefs.getString(LOG, null))
            // While it runs, nothing stopped it; only a fresh start has to ask.
            val stopped = if (current == null && known != null) stoppedAfter(context, known.seen) else null
            val log = known ?: ListenerHealth(now, now, boot)
            log.look(now, boot, delivers, stopped)
            prefs.edit().putString(LOG, log.toJson()).apply()
            current = log
            written = now
            return log
        }

        /** When the app was first stopped after [moment]. Null when it was not, or the phone does not say. */
        private fun stoppedAfter(context: Context, moment: Long): Long? {
            // Not known: then it was right after it was last there.
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return moment
            return try {
                context.getSystemService(ActivityManager::class.java)
                    .getHistoricalProcessExitReasons(context.packageName, 0, 0)
                    .filter { it.processName == context.packageName && it.timestamp >= moment }
                    .minOfOrNull { it.timestamp }
            } catch (e: Exception) {
                null
            } ?: moment
        }

        /** For tests: as if the app had just been started. */
        @Synchronized
        internal fun forget() {
            current = null
            written = 0
        }
    }
}
