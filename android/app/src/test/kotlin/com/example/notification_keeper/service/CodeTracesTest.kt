package com.example.notification_keeper.service

import android.app.Notification
import android.app.NotificationManager
import android.app.Person
import android.content.Context
import android.os.UserHandle
import android.service.notification.StatusBarNotification
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.AppPreferenceEntity
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.rules.Planner
import com.example.notification_keeper.worker.CodeShredder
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
import java.io.File

/** A destroyed code is gone from everywhere this app had it, not only from its row. */
@RunWith(RobolectricTestRunner::class)
class CodeTracesTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private lateinit var listener: NotificationListener
    private val prefs get() = context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE)
    private val dao get() = AppDatabase.getDatabase(context).notificationDao()
    private val rows: List<NotificationEntity> get() = runBlocking { dao.getAll() }.sortedBy { it.id }
    private val memory get() = prefs.getString("capture_memory", null).orEmpty()
    private val alerts: List<Notification>
        get() = shadowOf(context.getSystemService(NotificationManager::class.java)).allNotifications

    @Before
    fun start() {
        runBlocking {
            for (app in listOf(BANK, OTHER)) AppDatabase.getDatabase(context).appPreferenceDao().insert(AppPreferenceEntity(app, true))
        }
        listen()
    }

    @After
    fun stop() = AppDatabase.forget()

    /** The phone starts the listener, for the first time or again. */
    private fun listen() {
        listener = Robolectric.buildService(NotificationListener::class.java).create().get()
    }

    /** A chat with these messages, each with its second. */
    private fun chat(vararg lines: Pair<Int, String>, app: String = BANK, postedAt: Int = lines.last().first) = post(
        app, postedAt,
        Notification.Builder(context, "c").setContentTitle("Banka").setCategory(Notification.CATEGORY_MESSAGE).setStyle(
            Notification.MessagingStyle(Person.Builder().setName("Siz").build()).also {
                for ((at, text) in lines) it.addMessage(text, T0 + at * 1000L, Person.Builder().setName("Banka").build())
            }
        ),
    )

    private fun plain(title: String, text: String, at: Int) =
        post(OTHER, at, Notification.Builder(context, "c").setContentTitle(title).setContentText(text))

    private fun post(app: String, at: Int, notification: Notification.Builder) {
        val built = notification.setSmallIcon(android.R.drawable.ic_menu_send).build()
        @Suppress("DEPRECATION")
        val sbn = StatusBarNotification(app, app, 1, null, 10123, 0, 0, built, UserHandle.getUserHandleForUid(10123), T0 + at * 1000L)
        runBlocking { listener.capture(sbn, live = true) }
    }

    private fun shred() = runBlocking { CodeShredder.shredAll(context) }

    private fun says(n: Notification) = n.extras.keySet().joinToString { n.extras.get(it).toString() }

    @Test
    fun `its alert goes with it, and a newer one stays`() {
        chat(0 to CODE)
        chat(0 to "Kodunuz 771144", app = OTHER)
        assertEquals(2, alerts.size)
        runBlocking { CodeShredder.shredAll(context, except = setOf(OTHER)) }
        assertTrue("771144" in says(alerts.single()))

        // The same app has only one alert: by now it is about another code.
        chat(0 to "Kodunuz 771144", 60 to "Kodunuz 553311", app = OTHER)
        prefs.edit().putInt(CodeShredder.PREF_KEY, 5).commit()
        runBlocking { dao.shredCode(rows.single { it.extractedCode == "771144" }.id, "Banka", "Kodunuz ••••••", null) }
        assertTrue("553311" in says(alerts.single()))
        shred()
        assertTrue(alerts.isEmpty())
    }

    @Test
    fun `a reminder of it goes as well`() = runBlocking {
        chat(0 to CODE)
        context.getSystemService(NotificationManager::class.java).cancelAll()
        dao.setReminder(rows.single().id, T0 + 1_000)
        Planner.run(context, T0 + 2_000)
        assertTrue("482913" in says(alerts.single()))
        shred()
        assertTrue(alerts.isEmpty())
    }

    @Test
    fun `nothing is kept that it could be worked out from`() {
        chat(0 to "Merhaba", 1 to CODE)
        plain("Banka", "$CODE.", 5)
        assertTrue("${CODE.hashCode()}" in memory)
        shred()
        assertFalse(memory, "${CODE.hashCode()}" in memory || "${"$CODE.".hashCode()}" in memory)
        assertTrue("the rest is remembered as before", "${"Merhaba".hashCode()}" in memory)
    }

    @Test
    fun `nor when the listener is not running`() {
        chat(0 to CODE)
        listener.onDestroy()
        shred()
        assertFalse("${CODE.hashCode()}" in memory)
    }

    @Test
    fun `the chat it came in is still known afterwards`() {
        chat(0 to "Merhaba", 1 to CODE)
        shred()
        for (at in listOf(90, 95)) {
            // The second time after a restart of the app.
            if (at == 95) listen()
            chat(*listOf(0 to "Merhaba", 1 to CODE, 90 to "Teşekkürler", 95 to "Selam").filter { it.first <= at }.toTypedArray())
            val row = rows[1]
            assertEquals("Doğrulama kodunuz ••••••", row.content)
            assertTrue(row.codeShredded)
            assertNull(row.extractedCode)
            assertNull("not taken for edited", row.earlierText)
            assertNull("nor for deleted", row.recalledAt)
        }
        assertEquals(listOf("Merhaba", "Doğrulama kodunuz ••••••", "Teşekkürler", "Selam"), rows.map { it.content })
        assertFalse("${CODE.hashCode()}" in memory)
    }

    @Test
    fun `deleted from the archive after that, it does not come back`() {
        chat(0 to CODE)
        shred()
        runBlocking { dao.deleteById(rows.single().id) }
        chat(0 to CODE, 60 to "Merhaba")
        assertEquals(listOf("Merhaba"), rows.map { it.content })
    }

    @Test
    fun `its sender can still delete it`() {
        chat(0 to "Merhaba", 1 to CODE, 2 to "Selam")
        shred()
        chat(0 to "Merhaba", 2 to "Selam", postedAt = 30)
        assertEquals(listOf(false, true, false), rows.map { it.recalledAt != null })
    }

    @Test
    fun `what earlier versions left is cleared, with the shredder off as well`() {
        chat(0 to "Merhaba", 1 to CODE)
        // As it was up to 2.8.4: only the row was changed.
        runBlocking { dao.shredCode(rows[1].id, "Banka", "Doğrulama kodunuz ••••••", null) }
        listen()
        runBlocking { CodeShredder.shredExpired(context) }
        assertFalse("${CODE.hashCode()}" in memory)
        assertTrue("${"Merhaba".hashCode()}" in memory)
        chat(0 to "Merhaba", 1 to CODE, 60 to "Selam")
        assertEquals(3, rows.size)
    }

    @Test
    fun `what earlier versions left is left alone where nobody can say whose it is`() {
        chat(1 to CODE, 1 to "Merhaba")
        runBlocking {
            dao.shredCode(rows[0].id, "Banka", "Doğrulama kodunuz ••••••", null)
            dao.deleteById(rows[1].id)
        }
        val before = memory
        runBlocking { CodeShredder.shredExpired(context) }
        assertEquals(before, memory)
    }

    @Test
    fun `it is not kept again when another notification brings it back`() {
        chat(0 to CODE)
        shred()
        // The phone knows nothing of what it took before.
        prefs.edit().remove("capture_memory").commit()
        listen()
        chat(0 to CODE, 60 to "Merhaba")
        assertEquals(listOf("Doğrulama kodunuz ••••••", "Merhaba"), rows.map { it.content })
        assertFalse("${CODE.hashCode()}" in memory)
    }

    @Test
    fun `a notification posted twice at once is one, and leaves nothing either`() {
        plain("Banka", CODE, 0)
        plain("Banka", CODE, 1)
        assertEquals(1, rows.size)
        shred()
        assertFalse("${CODE.hashCode()}" in memory)
    }

    @Test
    fun `a code in the title goes from there too`() {
        plain("482913 doğrulama kodunuz", "Kimseyle paylaşmayın", 0)
        assertEquals("482913", rows.single().extractedCode)
        shred()
        assertFalse("${"482913 doğrulama kodunuz".hashCode()}" in memory)
    }

    @Test
    fun `no file of the database has it any more`() {
        val folder = context.getDatabasePath("notification_keeper_database").parentFile!!
        fun found() = folder.listFiles()!!.filter { "482913" in it.readBytes().toString(Charsets.ISO_8859_1) }.map(File::getName)
        chat(0 to CODE)
        assertTrue(found().isNotEmpty())
        shred()
        assertEquals(emptyList<String>(), found())
    }

    private companion object {
        const val BANK = "com.example.bank"
        const val OTHER = "com.example.other"
        const val CODE = "Doğrulama kodunuz 482913"
        const val T0 = 1_800_000_000_000L
    }
}
