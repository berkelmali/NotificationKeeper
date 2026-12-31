package com.example.notification_keeper.data.database

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.data.entity.OutgoingEvent
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment

/**
 * An archive kept by an older version of the app opens in this one with
 * everything in it. Room compares the upgraded database with what it expects
 * and refuses to open it when a column or an index is off, so opening it is
 * most of the test.
 */
@RunWith(RobolectricTestRunner::class)
class AppDatabaseUpgradeTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private var opened: AppDatabase? = null

    @After
    fun close() {
        opened?.close()
    }

    /** An archive as version [version] of the database left it on a phone. */
    private fun older(version: Int, vararg statements: String) {
        val file = context.getDatabasePath("notification_keeper_database")
        file.parentFile?.mkdirs()
        SQLiteDatabase.openOrCreateDatabase(file, null).use { db ->
            statements.forEach { db.execSQL(it) }
            db.version = version
        }
    }

    private fun open(): AppDatabase = AppDatabase.build(context).also { opened = it }

    private fun rows(): List<NotificationEntity> = runBlocking { open().notificationDao().getAll() }

    private fun indices(db: AppDatabase): List<String> =
        db.openHelper.readableDatabase.query("PRAGMA index_list(notifications)").use { cursor ->
            generateSequence { if (cursor.moveToNext()) cursor.getString(cursor.getColumnIndexOrThrow("name")) else null }
                .toList()
        }

    @Test
    fun `the very first archive comes through every upgrade`() {
        older(
            1,
            """CREATE TABLE notifications (id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, packageName TEXT NOT NULL,
               title TEXT, content TEXT, subText TEXT, timestamp INTEGER NOT NULL, category TEXT, groupKey TEXT,
               isGroupSummary INTEGER NOT NULL, messagingUser TEXT)""",
            "CREATE TABLE app_preferences (packageName TEXT NOT NULL, isMonitored INTEGER NOT NULL, PRIMARY KEY(packageName))",
            "INSERT INTO notifications (packageName, title, content, timestamp, isGroupSummary) VALUES ('com.whatsapp', 'Ayşe', 'Merhaba 👋', 5, 0)",
            "INSERT INTO app_preferences VALUES ('com.whatsapp', 1)",
        )
        val row = rows().single()
        assertEquals("Ayşe", row.title)
        assertEquals("Merhaba 👋", row.content)
        assertFalse(row.isRead || row.isStarred || row.isOtp || row.isPriorityFlagged || row.codeShredded || row.isOwn)
        assertNull(row.imagePath)
        assertNull(row.recalledAt)
        assertNull(row.earlierText)
        val app = runBlocking { opened!!.appPreferenceDao().get("com.whatsapp")!! }
        assertTrue(app.isMonitored)
        assertFalse("kept in full, as before", app.titleOnly)
        assertNull("for as long as all the others", app.retentionDays)
    }

    @Test
    fun `an archive of version 7 keeps everything that was marked in it`() {
        older(7, *VERSION_7, FULL_ROW)
        val row = rows().single()
        assertTrue(row.isRead && row.isStarred && row.isOtp && row.isPriorityFlagged)
        assertEquals("iş,önemli", row.tags)
        assertEquals("482913", row.extractedCode)
        assertEquals("/photos/a.jpg", row.imagePath)
        assertEquals(1_700_000_009_000L, row.recalledAt)
    }

    @Test
    fun `an upgraded archive is indexed like a new one`() {
        older(7, *VERSION_7)
        val upgraded = indices(open()).sorted()
        opened!!.close()
        context.deleteDatabase("notification_keeper_database")
        assertEquals(upgraded, indices(open()).sorted())
        assertEquals(2, upgraded.size)
    }

    @Test
    fun `a sender whose name was shredded gets it back`() {
        fun row(title: String, sender: String?, shredded: Boolean = true) =
            "INSERT INTO notifications (packageName, title, content, timestamp, isGroupSummary, messagingUser, isRead, " +
                "isStarred, isOtp, isPriorityFlagged, codeShredded) VALUES ('sms', '$title', 'Kodunuz ••••••', 1, 0, " +
                (sender?.let { "'$it'" } ?: "NULL") + ", 0, 0, 1, 0, ${if (shredded) 1 else 0})"
        older(
            7, *VERSION_7,
            row("••••", "2273"),
            row("+90 ••• ••• •• 67", "+90 532 123 45 67"),
            // Nothing to go by, or not the same name.
            row("••••", null),
            row("•••• kodunuz", "Banka"),
            row("Oda ••••", "Oda 12345"),
            row("••••", "2273", shredded = false),
        )
        assertEquals(
            listOf("2273", "+90 532 123 45 67", "••••", "•••• kodunuz", "Oda ••••", "••••"),
            rows().sortedBy { it.id }.map { it.title }
        )
    }

    @Test
    fun `what the paired phone sent is kept once, and apart from this phone's own`() = runBlocking {
        older(7, *VERSION_7, FULL_ROW)
        val db = open()
        val dao = db.notificationDao()
        val own = dao.getAll().single()
        assertNull(own.sourceDevice)
        // The same chat on both phones: the same app, moment and words.
        val remote = own.copy(id = 0, sourceDevice = "Evdeki Cihaz", imagePath = null)
        val id = db.bridgeDao().receive("event", remote, now = 5)!!
        assertNull(db.bridgeDao().receive("event", remote, now = 6))
        dao.deleteById(id)
        assertNull("not back once it was deleted", db.bridgeDao().receive("event", remote, now = 7))
        db.bridgeDao().receive("another", remote, now = 8)

        assertEquals(listOf(own.id), dao.getAtMoment(own.packageName, own.timestamp).map { it.id })
        assertEquals(own.id, dao.findDuplicate(own.packageName, own.title, own.content, 0)?.id)
        assertEquals(own.id, dao.findLatestMatch(own.packageName, own.title, own.content)?.id)
        assertNull(dao.findWithoutPicture(own.packageName, own.title, own.content, 0))
        assertTrue(dao.getWithoutFile(own.packageName, 0).isEmpty())
        dao.deleteById(own.id)
        assertNull(dao.findDuplicate(own.packageName, own.title, own.content, 0))
        assertNull(dao.findLatestMatch(own.packageName, own.title, own.content))
        assertFalse(dao.namesSenders(own.packageName, null))
    }

    @Test
    fun `what waits for the paired phone goes in order, and not after a day`() = runBlocking {
        val dao = open().bridgeDao()
        for (at in listOf(3L, 1L, 2L)) dao.enqueue(OutgoingEvent("e$at", "sealed", at))
        dao.enqueue(OutgoingEvent("e1", "again", 9))
        assertEquals(listOf("e1", "e2"), dao.waiting(2).map { it.id })
        dao.sent("e1")
        dao.dropOlderThan(3)
        assertEquals(listOf("e3"), dao.waiting(9).map { it.id })
    }

    private companion object {
        /** What Room made of the entities at version 7. */
        val VERSION_7 = arrayOf(
            "CREATE TABLE IF NOT EXISTS `notifications` (`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, `packageName` TEXT NOT NULL, `title` TEXT, `content` TEXT, `subText` TEXT, `timestamp` INTEGER NOT NULL, `category` TEXT, `groupKey` TEXT, `isGroupSummary` INTEGER NOT NULL, `messagingUser` TEXT, `isRead` INTEGER NOT NULL, `isStarred` INTEGER NOT NULL, `tags` TEXT, `isOtp` INTEGER NOT NULL, `extractedCode` TEXT, `isPriorityFlagged` INTEGER NOT NULL, `imagePath` TEXT, `recalledAt` INTEGER, `codeShredded` INTEGER NOT NULL)",
            "CREATE TABLE IF NOT EXISTS `app_preferences` (`packageName` TEXT NOT NULL, `isMonitored` INTEGER NOT NULL, `snoozedUntil` INTEGER, PRIMARY KEY(`packageName`))",
            "CREATE TABLE IF NOT EXISTS room_master_table (id INTEGER PRIMARY KEY,identity_hash TEXT)",
            "INSERT OR REPLACE INTO room_master_table (id,identity_hash) VALUES(42, 'eb1526e8cd303e3eb5807e52dc776f1d')",
        )

        const val FULL_ROW =
            "INSERT INTO notifications (packageName, title, content, timestamp, isGroupSummary, messagingUser, isRead, " +
                "isStarred, tags, isOtp, extractedCode, isPriorityFlagged, imagePath, recalledAt, codeShredded) VALUES " +
                "('com.whatsapp', 'Ayşe', 'Kod 482913', 1700000000000, 0, 'Ayşe', 1, 1, 'iş,önemli', 1, '482913', 1, " +
                "'/photos/a.jpg', 1700000009000, 0)"
    }
}
