package com.example.notification_keeper.worker

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class ExportCleanupTest {
    @get:Rule
    val folder = TemporaryFolder()

    private val now = 1_700_000_000_000L
    private lateinit var cache: File

    @Before
    fun setUp() {
        cache = folder.newFolder("cache")
    }

    private fun file(path: String, minutesOld: Long): File = File(cache, path).apply {
        parentFile?.mkdirs()
        writeText("x")
        assertTrue(setLastModified(now - minutesOld * 60_000))
    }

    @Test
    fun `copies of the archive are deleted once they have been passed on`() {
        val copies = listOf(
            file("notifications_export.csv", 90),
            file("notifications_export.json", 90),
            file("notification_keeper_backup_1700000000000.nkbackup", 90),
            file("exports/Ayşe Yılmaz.txt", 90),
            file("share_plus/notifications_export.csv", 90),
            file("share_plus/3f2a.jpg", 90),
            file("file_picker/1700000000000/yedek.nkbackup", 90),
            file("restore/half-a-photo", 90),
        )
        assertEquals(copies.size, ExportCleanup.run(cache, now))
        assertTrue(copies.none { it.exists() })
    }

    @Test
    fun `one that may still be read stays`() {
        val shared = file("share_plus/notifications_export.csv", 5)
        assertEquals(0, ExportCleanup.run(cache, now))
        assertTrue(shared.exists())
    }

    @Test
    fun `deleting everything does not wait for that`() {
        val shared = file("share_plus/notifications_export.csv", 0)
        assertEquals(1, ExportCleanup.run(cache, now, olderThanMs = 0))
        assertFalse(shared.exists())
    }

    @Test
    fun `what others keep in the cache is left alone`() {
        val others = listOf(
            file("notes.csv", 9000),
            file("WebView/index", 9000),
            file("my_notifications_export.csv.tmp", 9000),
        )
        assertEquals(0, ExportCleanup.run(cache, now, olderThanMs = 0))
        assertTrue(others.all { it.exists() })
    }

    @Test
    fun `an empty cache is fine`() {
        assertEquals(0, ExportCleanup.run(File(cache, "missing"), now))
    }
}
