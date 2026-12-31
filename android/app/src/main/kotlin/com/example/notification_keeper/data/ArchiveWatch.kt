package com.example.notification_keeper.data

import android.content.Context
import android.database.Cursor
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/**
 * Which rows of the archive are not as the app last read them.
 *
 * Live updates name most of what changes, but not all, and reading the whole
 * archive again each time the app comes to the front took it seconds once that
 * had grown large. Going through the rows here, with a number for each, does not
 * hold up the screen and takes a fraction of that.
 */
object ArchiveWatch {
    private class Rows(val ids: LongArray, val marks: IntArray)

    private val lock = Mutex()
    private var known: Rows? = null

    /** The app is about to read the archive: whatever changes from now on counts. */
    suspend fun start(context: Context) = lock.withLock { known = read(context) }

    /**
     * The [count] newest rows, for a screen that is waiting for them: going
     * through a large archive has to wait for its first [page]. One that is no
     * larger than this is read again after it was looked at, there being no page.
     */
    suspend fun newest(context: Context, count: Int): List<NotificationEntity> {
        val dao = AppDatabase.getDatabase(context).notificationDao()
        val rows = dao.getNewest(count)
        if (rows.size >= count) return rows
        start(context)
        return dao.getNewest(count)
    }

    /** The rows after the one with this id. The first page starts over. */
    suspend fun page(context: Context, after: Long, limit: Int): List<NotificationEntity> {
        if (after == 0L) start(context)
        return AppDatabase.getDatabase(context).notificationDao().getPageAfter(after, limit)
    }

    /** What changed, came or went since the last call. Null when the app has not read anything yet. */
    suspend fun changes(context: Context): List<Long>? = lock.withLock {
        val before = known ?: return null
        val now = read(context)
        known = now
        val changed = mutableListOf<Long>()
        var a = 0
        var b = 0
        while (a < before.ids.size || b < now.ids.size) {
            val was = if (a < before.ids.size) before.ids[a] else Long.MAX_VALUE
            val has = if (b < now.ids.size) now.ids[b] else Long.MAX_VALUE
            if (was != has || before.marks[a] != now.marks[b]) changed += minOf(was, has)
            if (was <= has) a++
            if (has <= was) b++
        }
        changed
    }

    /** For tests, each of which starts with a phone of its own. */
    internal fun forget() {
        known = null
    }

    /**
     * Everything about a row that can change. Of a text its length is enough:
     * one that is edited also gets longer in what it said before, and one whose
     * code is destroyed is marked as such.
     */
    private const val COLUMNS = "id, timestamp, isRead, isStarred, tags, isOtp, extractedCode IS NULL, isPriorityFlagged, imagePath, " +
        "recalledAt, codeShredded, length(title), length(content), length(earlierText), attachmentPath, attachmentName, remindAt, digestAt"

    private fun read(context: Context): Rows {
        AppDatabase.getDatabase(context).openHelper.readableDatabase.query("SELECT $COLUMNS FROM notifications ORDER BY id").use { rows ->
            val ids = LongArray(rows.count)
            val marks = IntArray(ids.size)
            var i = 0
            while (i < ids.size && rows.moveToNext()) {
                ids[i] = rows.getLong(0)
                marks[i++] = mark(rows)
            }
            return if (i == ids.size) Rows(ids, marks) else Rows(ids.copyOf(i), marks.copyOf(i))
        }
    }

    private fun mark(row: Cursor): Int {
        var mark = 17
        for (column in 1 until row.columnCount) {
            mark = 31 * mark + when (row.getType(column)) {
                Cursor.FIELD_TYPE_NULL -> 0
                Cursor.FIELD_TYPE_INTEGER -> row.getLong(column).hashCode() + 1
                else -> row.getString(column).hashCode()
            }
        }
        return mark
    }
}
