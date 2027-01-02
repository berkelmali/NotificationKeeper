package com.example.notification_keeper.worker

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.os.Looper
import androidx.work.CoroutineWorker
import androidx.work.ListenableWorker.Result
import androidx.work.testing.TestListenableWorkerBuilder
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import java.io.File

/** What runs while the app is closed, run as WorkManager does. */
@RunWith(RobolectricTestRunner::class)
class WorkersTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private val dao get() = AppDatabase.getDatabase(context).notificationDao()
    private val rows get() = runBlocking { dao.getAll() }.sortedBy { it.timestamp }
    private val prefs get() = context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE)

    @After
    fun stop() = AppDatabase.forget()

    /** In the background, as some of it is done on the main thread, which is this one. */
    private inline fun <reified W : CoroutineWorker> run(): Result {
        val worker = TestListenableWorkerBuilder<W>(context).build()
        val work = CoroutineScope(Dispatchers.IO).async { worker.doWork() }
        val deadline = System.nanoTime() + 20_000_000_000
        while (!work.isCompleted && System.nanoTime() < deadline) {
            shadowOf(Looper.getMainLooper()).idle()
            Thread.sleep(5)
        }
        assertTrue("It does not come to an end", work.isCompleted)
        return runBlocking { work.await() }
    }

    private fun keep(text: String, minutesAgo: Long, code: String? = null, image: String? = null) = runBlocking {
        dao.insert(
            NotificationEntity(
                packageName = "com.example.bank", title = "Banka", content = text, subText = null,
                timestamp = System.currentTimeMillis() - minutesAgo * 60_000, category = null, groupKey = null,
                isGroupSummary = false, messagingUser = null, isOtp = code != null, extractedCode = code, imagePath = image,
            )
        )
    }

    @Test
    fun `the daily cleanup deletes what is old, with its photo, and copies that were shared`() {
        val photo = File(context.filesDir, "old.jpg").apply { writeText("x") }
        val shared = File(context.cacheDir, "notifications_export.csv").apply { writeText("x") }
        shared.setLastModified(System.currentTimeMillis() - 2 * ExportCleanup.GRACE_MS)
        val justShared = File(context.cacheDir, "notifications_export.json").apply { writeText("x") }
        keep("old", 31 * 24 * 60, image = photo.path)
        keep("new", 5)
        prefs.edit().putInt("retention_days", 30).commit()

        assertEquals(Result.success(), run<RetentionWorker>())
        assertEquals(listOf("new"), rows.map { it.content })
        assertFalse(photo.exists())
        assertFalse(shared.exists())
        assertTrue(justShared.exists())
    }

    @Test
    fun `without a time to keep them for, nothing is deleted`() {
        keep("old", 900 * 24 * 60)
        assertEquals(Result.success(), run<RetentionWorker>())
        assertEquals(1, rows.size)
    }

    @Test
    fun `a code goes once its time is over, and only then`() {
        keep("Kodunuz 482913", 20, code = "482913")
        keep("Kodunuz 771144", 2, code = "771144")
        assertEquals(Result.success(), run<CodeShredWorker>())
        assertEquals("it is switched off", listOf("Kodunuz 482913", "Kodunuz 771144"), rows.map { it.content })

        prefs.edit().putInt(CodeShredder.PREF_KEY, 15).commit()
        assertEquals(Result.success(), run<CodeShredWorker>())
        assertEquals(listOf("Kodunuz ••••••", "Kodunuz 771144"), rows.map { it.content })
        assertEquals(listOf(null, "771144"), rows.map { it.extractedCode })
        assertEquals(listOf(true, false), rows.map { it.codeShredded })
    }

    @Test
    fun `the clipboard is empty after its worker ran`() {
        val clipboard = context.getSystemService(ClipboardManager::class.java)
        clipboard.setPrimaryClip(ClipData.newPlainText("", "482913"))
        assertEquals(Result.success(), run<ClipboardClearWorker>())
        assertFalse(clipboard.hasPrimaryClip())
    }
}
