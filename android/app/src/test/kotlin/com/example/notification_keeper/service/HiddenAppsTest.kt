package com.example.notification_keeper.service

import android.app.Notification
import android.app.NotificationManager
import android.content.Context
import android.os.UserHandle
import android.service.notification.StatusBarNotification
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.AppPreferenceEntity
import com.example.notification_keeper.rules.Planner
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf

/** What an app behind the PIN sends is kept, and nothing outside the app says what it was. */
@RunWith(RobolectricTestRunner::class)
class HiddenAppsTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private lateinit var listener: NotificationListener
    private val prefs get() = context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE)
    private val dao get() = AppDatabase.getDatabase(context).notificationDao()
    private val shown: List<Notification>
        get() = shadowOf(context.getSystemService(NotificationManager::class.java)).allNotifications

    @Before
    fun start() {
        runBlocking { AppDatabase.getDatabase(context).appPreferenceDao().insert(AppPreferenceEntity(SECRET, true)) }
        listener = Robolectric.buildService(NotificationListener::class.java).create().get()
        listener.clear = {}
        HiddenApps.set(context, listOf(SECRET))
    }

    @After
    fun stop() = AppDatabase.forget()

    private fun post(text: String, at: Long) = runBlocking {
        val notification = Notification.Builder(context, "c").setSmallIcon(android.R.drawable.ic_menu_send)
            .setContentTitle("Ayşe").setContentText(text).build()
        @Suppress("DEPRECATION")
        listener.capture(
            StatusBarNotification(SECRET, SECRET, at.toInt(), null, 10123, 0, 0, notification, UserHandle.getUserHandleForUid(10123), at),
            live = true,
        )
    }

    private fun texts(n: Notification) = n.extras.keySet().map { n.extras.get(it).toString() }.joinToString()

    @Test
    fun `it is kept, but in no number, widget or tile`() {
        val now = System.currentTimeMillis()
        post("Doğrulama kodunuz 482913", now)
        runBlocking {
            assertEquals("482913", dao.getAll().single().extractedCode)
            val hidden = HiddenApps.of(context)
            assertEquals(1, dao.getCount())
            assertEquals(0, dao.getCount(hidden) + dao.getTodayCount(0, hidden) + dao.getWeekCount(0, hidden) + dao.countBetween(0, now, hidden))
            assertTrue(dao.getRecent(4, hidden).isEmpty() && dao.getCountByApp(hidden).isEmpty() && dao.getTodayNotifications(0, hidden).isEmpty())
            assertNull(LastCode.get(context))
        }
    }

    @Test
    fun `an alert says that something came, not what`() {
        post("Doğrulama kodunuz 482913", System.currentTimeMillis())
        val alert = shown.single()
        assertFalse(texts(alert), "482913" in texts(alert) || "Ayşe" in texts(alert))
        assertTrue(alert.actions.isNullOrEmpty())
    }

    @Test
    fun `an alert from before it was hidden goes`() {
        HiddenApps.set(context, emptyList())
        post("Doğrulama kodunuz 482913", System.currentTimeMillis())
        assertTrue("482913" in texts(shown.single()))
        HiddenApps.set(context, listOf(SECRET))
        assertTrue(shown.isEmpty())
    }

    @Test
    fun `a digest says that something was held back, a reminder not what`() = runBlocking {
        prefs.edit().putString(
            Planner.PREF_RULES, """[{"id":"d","name":"","on":true,"apps":[],"words":["indirim"],"action":"digest","tag":null}]"""
        ).commit()
        Planner.run(context, T0)
        post("indirim başladı", T0 + 1_000)
        val next = Planner.nextTime(Planner.digestTimes(context), T0)!!
        Planner.run(context, next)
        assertEquals("1 notification held back", shown.single().extras.getString(Notification.EXTRA_TITLE))
        assertFalse("indirim" in texts(shown.single()))
        context.getSystemService(NotificationManager::class.java).cancelAll()
        dao.setReminder(dao.getAll().single().id, next + 1_000)
        Planner.run(context, next + 2_000)
        assertFalse(texts(shown.single()), "indirim" in texts(shown.single()) || "Ayşe" in texts(shown.single()))
    }

    private companion object {
        const val SECRET = "com.example.secret"
        const val T0 = 1_800_000_000_000L
    }
}
