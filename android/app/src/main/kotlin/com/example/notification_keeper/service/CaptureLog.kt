package com.example.notification_keeper.service

/**
 * What became of the last notifications, for "why is this one not here?". Only
 * the app, the time and the reason, and only in memory: it is gone with the
 * process and is in no backup.
 */
object CaptureLog {
    enum class Outcome { KEPT, KNOWN, NOT_MONITORED, PAUSED, ONGOING, SUMMARY, PLAYER, EMPTY, DISCARDED, SWEPT }

    class Entry(val at: Long, val packageName: String, val outcome: Outcome)

    private const val SIZE = 200
    private val entries = ArrayDeque<Entry>()

    @Synchronized
    fun add(packageName: String, outcome: Outcome, at: Long = System.currentTimeMillis()) {
        // A download posts itself again every second.
        val last = entries.lastOrNull()
        if (last != null && last.packageName == packageName && last.outcome == outcome) entries.removeLast()
        entries.addLast(Entry(at, packageName, outcome))
        if (entries.size > SIZE) entries.removeFirst()
    }

    /** The latest first. */
    @Synchronized
    fun entries(): List<Entry> = entries.reversed()

    @Synchronized
    fun clear() = entries.clear()
}
