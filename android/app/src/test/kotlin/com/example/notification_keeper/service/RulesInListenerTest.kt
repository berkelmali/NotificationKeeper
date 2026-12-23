package com.example.notification_keeper.service

import android.app.AlarmManager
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
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf

/** The user's rules, from a posted notification to the shade, the archive and the digest. */
@RunWith(RobolectricTestRunner::class)
class RulesInListenerTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private lateinit var listener: NotificationListener
    private val cleared = mutableListOf<String>()
    private val prefs get() = context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE)
    private val dao get() = AppDatabase.getDatabase(context).notificationDao()
    private val rows get() = runBlocking { dao.getAll() }.sortedBy { it.timestamp }
    private val shown: List<Notification>
        get() = shadowOf(context.getSystemService(NotificationManager::class.java)).allNotifications

    @Before
    fun start() {
        CaptureLog.clear()
        runBlocking { AppDatabase.getDatabase(context).appPreferenceDao().insert(AppPreferenceEntity(SHOP, true)) }
        listener = Robolectric.buildService(NotificationListener::class.java).create().get()
        listener.clear = { cleared += it }
    }

    @After
    fun stop() = AppDatabase.forget()

    private fun rule(action: String, words: String, tag: String? = null) =
        """{"id":"$action","name":"","on":true,"apps":[],"words":["$words"],"action":"$action","tag":${tag?.let { "\"$it\"" }}}"""

    private fun setRules(vararg rules: String) {
        prefs.edit().putString(Planner.PREF_RULES, "[${rules.joinToString()}]").commit()
    }

    private fun post(text: String, at: Long, flags: Int = 0) = runBlocking {
        val notification = Notification.Builder(context, "shop").setSmallIcon(android.R.drawable.ic_menu_send)
            .setContentTitle("Mağaza").setContentText(text).build().apply { this.flags = this.flags or flags }
        @Suppress("DEPRECATION")
        listener.capture(
            StatusBarNotification(SHOP, SHOP, at.toInt(), null, 10123, 0, 0, notification, UserHandle.getUserHandleForUid(10123), T0 + at),
            live = true,
        )
    }

    @Test
    fun `a swept notification is kept, and gone from the shade`() {
        setRules(rule("sweep", "indirim", tag = "reklam"))
        post("Dev indirim başladı", 0)
        post("Siparişin yola çıktı", 1_000)
        assertEquals(2, rows.size)
        assertEquals("reklam", rows[0].tags)
        assertEquals("only the first one", 1, cleared.size)
        assertEquals(CaptureLog.Outcome.KEPT, CaptureLog.entries().first().outcome)
    }

    @Test
    fun `a code is neither swept nor thrown away, nor is one the user looks out for`() {
        setRules(rule("sweep", "kod"), rule("discard", "indirim"))
        prefs.edit().putStringSet("priority_keywords", setOf("iade")).commit()
        post("Doğrulama kodunuz 482913, indirim için girin", 0)
        post("Kodlu iade işlemi tamam", 1_000)
        post("Yüzde elli indirim", 2_000)
        assertEquals(2, rows.size)
        assertTrue(cleared.isEmpty())
        assertEquals(CaptureLog.Outcome.DISCARDED, CaptureLog.entries().first().outcome)
        // It stays out when the shade is gone through again.
        post("Yüzde elli indirim", 2_000)
        assertEquals(2, rows.size)
        post("Indirimli ürünün iade edildi", 3_000)
        assertEquals("a keyword outweighs the rule", 3, rows.size)
        assertTrue(rows.last().isPriorityFlagged)
    }

    @Test
    fun `a chat stays in the shade while it has what was not kept`() = runBlocking {
        setRules(rule("sweep", "indirim"))
        val prefs = AppDatabase.getDatabase(context).appPreferenceDao()
        val now = System.currentTimeMillis()
        prefs.insert(AppPreferenceEntity(SHOP, true, snoozedUntil = now - 10_000, snoozedFrom = now - 60_000))
        chat(now, "indirim, duraklatılmışken" to now - 30_000, "indirim, sonra" to now)
        assertEquals(listOf("indirim, sonra"), rows.map { it.content })
        assertTrue(cleared.isEmpty())
    }

    private fun chat(at: Long, vararg messages: Pair<String, Long>) = runBlocking {
        val style = Notification.MessagingStyle(android.app.Person.Builder().setName("Ben").build())
        for ((text, time) in messages) style.addMessage(text, time, android.app.Person.Builder().setName("Ayşe").build())
        val notification = Notification.Builder(context, "shop").setSmallIcon(android.R.drawable.ic_menu_send).setStyle(style).build()
        @Suppress("DEPRECATION")
        listener.capture(
            StatusBarNotification(SHOP, SHOP, 77, null, 10123, 0, 0, notification, UserHandle.getUserHandleForUid(10123), at), live = true,
        )
    }

    @Test
    fun `an alert comes in quiet hours when a rule says so`() {
        prefs.edit().putBoolean("quiet_hours_enabled", true).putInt("quiet_hours_start_hour", 0)
            .putInt("quiet_hours_end_hour", 23).putInt("quiet_hours_end_minute", 59).commit()
        setRules(rule("alert", "nöbet"))
        post("Toplantı var", 0)
        assertTrue(shown.isEmpty())
        post("Nöbet değişti", 1_000)
        assertEquals(1, shown.size)
        assertTrue(rows.last().isPriorityFlagged)
    }

    @Test
    fun `what is held back is told about once, at the time of the digest`() = runBlocking {
        setRules(rule("digest", "indirim"))
        Planner.run(context, T0)
        post("indirim 1", 1_000)
        post("indirim 2", 2_000)
        assertEquals(2, cleared.size)
        assertEquals(listOf(0L, 0L), rows.map { it.digestAt })
        assertTrue(shown.isEmpty())
        val next = Planner.nextTime(Planner.digestTimes(context), T0)!!
        Planner.run(context, T0 + 3_000)
        assertEquals(next, shadowOf(context.getSystemService(AlarmManager::class.java)).scheduledAlarms.last().triggerAtMs)
        assertTrue(shown.isEmpty())
        Planner.run(context, next)
        assertEquals("2 notifications held back", shown.single().extras.getString(Notification.EXTRA_TITLE))
        assertEquals(listOf(next, next), rows.map { it.digestAt })
        context.getSystemService(NotificationManager::class.java).cancelAll()
        Planner.run(context, next + 60_000)
        assertTrue(shown.isEmpty())
    }

    @Test
    fun `a reminder comes when it is due, and keeps its notification until then`() = runBlocking {
        post("Fatura son gün", 0)
        val id = rows.single().id
        dao.setReminder(id, T0 + 60_000)
        Planner.run(context, T0 + 1_000)
        assertTrue(shown.isEmpty())
        assertEquals("the cleanup leaves it", 0, dao.deleteOlderThan(T0 + 100_000))
        Planner.run(context, T0 + 60_000)
        assertEquals("Fatura son gün", shown.single().extras.getString(Notification.EXTRA_TEXT))
        assertNull(rows.single().remindAt)
        prefs.edit().putBoolean("vault_on", true).commit()
        dao.setReminder(id, T0 + 70_000)
        Planner.run(context, T0 + 70_000)
        assertTrue("nothing of it with the vault on", shown.none { "Fatura" in it.extras.getString(Notification.EXTRA_TEXT).orEmpty() })
        assertNotNull(shown.single())
    }

    @Test
    fun `while notifications are blocked, reminders and the digest wait`() = runBlocking {
        setRules(rule("digest", "indirim"))
        Planner.run(context, T0)
        post("indirim başladı", 1_000)
        val next = Planner.nextTime(Planner.digestTimes(context), T0)!!
        dao.setReminder(rows.single().id, next)
        val manager = shadowOf(context.getSystemService(NotificationManager::class.java))
        manager.setNotificationsEnabled(false)
        Planner.run(context, next + 1_000)
        assertTrue(shown.isEmpty())
        assertEquals(next, rows.single().remindAt)
        assertEquals(0L, rows.single().digestAt)
        val alarm = shadowOf(context.getSystemService(AlarmManager::class.java)).scheduledAlarms.last()
        assertTrue("no alarm a second for what is due already", alarm.triggerAtMs > next + 60_000)
        manager.setNotificationsEnabled(true)
        Planner.run(context, next + 60_000)
        assertEquals(2, shown.size)
        assertNull(rows.single().remindAt)
    }

    @Test
    fun `it is known why something was not kept`() {
        post("Çalan şarkı", 0)
        listener.onNotificationPosted(sbn(Notification.FLAG_ONGOING_EVENT))
        listener.onNotificationPosted(sbn(Notification.FLAG_GROUP_SUMMARY))
        assertEquals(
            listOf(CaptureLog.Outcome.SUMMARY, CaptureLog.Outcome.ONGOING, CaptureLog.Outcome.KEPT),
            CaptureLog.entries().map { it.outcome }
        )
    }

    @Suppress("DEPRECATION")
    private fun sbn(flags: Int) = StatusBarNotification(
        SHOP, SHOP, 9, null, 10123, 0, 0,
        Notification.Builder(context, "shop").setContentText("x").build().apply { this.flags = this.flags or flags },
        UserHandle.getUserHandleForUid(10123), T0
    )

    private companion object {
        const val SHOP = "com.example.shop"
        const val T0 = 1_800_000_000_000L
    }
}
