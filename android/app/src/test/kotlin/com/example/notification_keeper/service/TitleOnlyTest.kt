package com.example.notification_keeper.service

import android.app.Notification
import android.app.NotificationManager
import android.app.Person
import android.content.Context
import android.graphics.Bitmap
import android.os.UserHandle
import android.service.notification.StatusBarNotification
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.AppPreferenceEntity
import com.example.notification_keeper.media.KeptFiles
import com.example.notification_keeper.rules.Planner
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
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

/** An app of which only the titles are kept, from the notification to the archive. */
@RunWith(RobolectricTestRunner::class)
class TitleOnlyTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private lateinit var listener: NotificationListener
    private val prefs get() = context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE)
    private val db get() = AppDatabase.getDatabase(context)
    private val rows get() = runBlocking { db.notificationDao().getAll() }.sortedBy { it.id }
    private val shown get() = shadowOf(context.getSystemService(NotificationManager::class.java)).allNotifications

    @Before
    fun start() {
        CaptureLog.clear()
        runBlocking { db.appPreferenceDao().insert(AppPreferenceEntity(BANK, true, titleOnly = true)) }
        listen()
    }

    private fun listen() {
        listener = Robolectric.buildService(NotificationListener::class.java).create().get()
    }

    @After
    fun stop() = AppDatabase.forget()

    private fun capture(notification: Notification, at: Long, id: Int = 1) = runBlocking {
        @Suppress("DEPRECATION")
        listener.capture(
            StatusBarNotification(BANK, BANK, id, null, 10123, 0, 0, notification, UserHandle.getUserHandleForUid(10123), at), live = true,
        )
    }

    private fun builder() = Notification.Builder(context, "bank").setSmallIcon(android.R.drawable.ic_menu_send)

    private fun post(title: String?, text: String, at: Long, picture: Boolean = false, id: Int = 1) = capture(
        builder().setContentTitle(title).setContentText(text).setSubText("Hesap 42").apply {
            if (picture) style = Notification.BigPictureStyle().bigPicture(Bitmap.createBitmap(8, 8, Bitmap.Config.ARGB_8888))
        }.build(), at, id,
    )

    private fun chat(at: Long, vararg messages: Pair<String, Long>) {
        val style = Notification.MessagingStyle(Person.Builder().setName("Ben").build())
        for ((text, time) in messages) style.addMessage(text, time, Person.Builder().setName("Ayşe").build())
        capture(builder().setCategory(Notification.CATEGORY_MESSAGE).setStyle(style).build(), at)
    }

    private fun setTitleOnly(on: Boolean) = runBlocking { db.appPreferenceDao().setTitleOnly(BANK, on) }

    @Test
    fun `that something came is kept, and nothing of what it says`() {
        post("Banka", "Hesabınızdan 1.250 TL çekildi", T0, picture = true)
        val row = rows.single()
        assertEquals("Banka", row.title)
        assertEquals(T0, row.timestamp)
        assertNull(row.content)
        assertNull(row.subText)
        assertNull(row.imagePath)
        assertEquals(0, KeptFiles.stats(context).first)
    }

    @Test
    fun `one without a title goes by its app's name`() {
        post(null, "Gizli bir şey", T0)
        assertFalse(rows.single().title.isNullOrBlank())
        assertNull(rows.single().content)
    }

    @Test
    fun `a code is not kept, not told, and leaves no number to find it by`() {
        val text = "Doğrulama kodunuz 482913"
        post("Banka", text, T0)
        val row = rows.single()
        assertFalse(row.isOtp)
        assertNull(row.extractedCode)
        assertTrue(shown.isEmpty())
        val memory = prefs.getString("capture_memory", null)
        assertNotNull(memory)
        assertFalse(memory!!.contains("${text.hashCode()}"))
        post("Banka", text, T0)
        assertEquals("still known when it is posted again", 1, rows.size)
    }

    @Test
    fun `a code in the title is one that can be destroyed`() {
        post("Kodunuz 482913", "Kimseyle paylaşmayın", T0)
        assertEquals("482913", rows.single().extractedCode)
        assertNull(rows.single().content)
    }

    @Test
    fun `rules and keywords still look at the text`() {
        prefs.edit().putStringSet("priority_keywords", setOf("havale"))
            .putString(Planner.PREF_RULES, """[{"id":"1","name":"","on":true,"apps":[],"words":["kampanya"],"action":"discard","tag":null}]""").commit()
        post("Banka", "Yeni kampanya", T0)
        assertTrue(rows.isEmpty())
        post("Banka", "Havale geldi", T0 + 5_000)
        assertTrue(rows.single().isPriorityFlagged)
        assertNull(rows.single().content)
        assertFalse(shown.single().extras.toString().contains("Havale"))
    }

    @Test
    fun `every message of a chat is a row, also in the same second, and none twice`() {
        chat(T0, "bir" to T0)
        chat(T0 + 10, "bir" to T0, "iki" to T0)
        chat(T0 + 20, "bir" to T0, "iki" to T0, "üç" to T0 + 1_000)
        assertEquals(3, rows.size)
        assertTrue(rows.all { it.content == null && it.title == "Ayşe" })
        // The phone was started again, and what was remembered is lost.
        prefs.edit().remove("capture_memory").commit()
        listen()
        chat(T0 + 30, "bir" to T0, "iki" to T0, "üç" to T0 + 1_000)
        assertEquals(3, rows.size)
    }

    @Test
    fun `an edit is not kept, and a deletion is still noticed`() {
        chat(T0, "bir" to T0, "iki" to T0 + 1_000, "üç" to T0 + 2_000)
        chat(T0 + 3_000, "bir" to T0, "iki buçuk" to T0 + 1_000, "üç" to T0 + 2_000)
        assertEquals(3, rows.size)
        assertTrue(rows.all { it.content == null && it.earlierText == null })
        chat(T0 + 4_000, "bir" to T0, "üç" to T0 + 2_000)
        assertEquals(listOf(T0 + 1_000), rows.filter { it.recalledAt != null }.map { it.timestamp })
    }

    @Test
    fun `switching it on or off changes nothing of what is kept already`() {
        setTitleOnly(false)
        post("Banka", "Önce", T0)
        setTitleOnly(true)
        post("Banka", "Önce", T0)
        post("Banka", "Arada", T0 + 60_000, picture = true)
        setTitleOnly(false)
        post("Banka", "Arada", T0 + 60_000, picture = true)
        post("Banka", "Sonra", T0 + 120_000)
        assertEquals(listOf("Önce", null, "Sonra"), rows.map { it.content })
        assertNull("its photo does not come after all", rows[1].imagePath)
    }

    private companion object {
        const val BANK = "com.example.bank"
        const val T0 = 1_790_000_000_000L
    }
}
