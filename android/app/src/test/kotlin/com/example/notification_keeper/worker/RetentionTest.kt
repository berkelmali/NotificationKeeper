package com.example.notification_keeper.worker

import android.content.Context
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import java.io.File
import java.util.concurrent.TimeUnit

/** The daily cleanup, with a time for all apps and a time of its own for some. */
@RunWith(RobolectricTestRunner::class)
class RetentionTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private val db get() = AppDatabase.getDatabase(context)
    private val left get() = runBlocking { db.notificationDao().getAll() }.map { "${it.packageName} ${it.content}" }.sorted()

    @After
    fun stop() = AppDatabase.forget()

    private fun keep(app: String, daysAgo: Long, starred: Boolean = false, remindAt: Long? = null, image: String? = null) = runBlocking {
        db.notificationDao().insert(
            NotificationEntity(
                packageName = app, title = "t", content = "$daysAgo", subText = null, timestamp = NOW - TimeUnit.DAYS.toMillis(daysAgo) - 1,
                category = null, groupKey = null, isGroupSummary = false, messagingUser = null, isStarred = starred,
                remindAt = remindAt, imagePath = image,
            )
        )
    }

    private fun forAll(days: Int) =
        context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE).edit().putInt("retention_days", days).commit()

    private fun forApp(app: String, days: Int?) = runBlocking { db.appPreferenceDao().setRetention(app, days) }

    private fun cleanUp() = runBlocking { RetentionWorker.cleanUp(context, NOW) }

    @Test
    fun `an app's own time counts for it, shorter or longer`() {
        for (app in listOf("bank", "chat", "diary")) for (days in listOf(3L, 10L, 60L)) keep(app, days)
        forAll(30)
        forApp("bank", 7)
        forApp("diary", 0)
        assertEquals(3, cleanUp())
        assertEquals(listOf("bank 3", "chat 10", "chat 3", "diary 10", "diary 3", "diary 60"), left)
    }

    @Test
    fun `it also works while nothing else is cleaned up`() {
        keep("bank", 10)
        keep("chat", 400)
        assertEquals(0, cleanUp())
        forApp("bank", 7)
        assertEquals(1, cleanUp())
        assertEquals(listOf("chat 400"), left)
    }

    @Test
    fun `going back to the setting for all apps takes its own away`() {
        keep("bank", 10)
        forApp("bank", 7)
        forApp("bank", null)
        assertEquals(0, cleanUp())
        forAll(5)
        assertEquals(1, cleanUp())
    }

    @Test
    fun `what is starred or to be reminded of stays, and a photo goes with its message`() {
        fun photo(name: String) = File(context.filesDir, name).apply { writeText("x") }
        val old = photo("old.jpg")
        val starred = photo("starred.jpg")
        keep("bank", 10, image = old.path)
        keep("bank", 11, starred = true, image = starred.path)
        keep("bank", 12, remindAt = NOW + 1)
        forApp("bank", 7)
        assertEquals(1, cleanUp())
        assertEquals(listOf("bank 11", "bank 12"), left)
        assertFalse(old.exists())
        assertTrue(starred.exists())
    }

    @Test
    fun `choosing a time does not switch an app on, nor off`() = runBlocking {
        val dao = db.appPreferenceDao()
        dao.setRetention("bank", 7)
        assertFalse(dao.get("bank")!!.isMonitored)
        dao.setMonitored(listOf("bank"), true)
        dao.setTitleOnly("bank", true)
        val app = dao.get("bank")!!
        assertTrue(app.isMonitored && app.titleOnly)
        assertEquals(7, app.retentionDays)
    }

    private companion object {
        const val NOW = 1_790_000_000_000L
    }
}
