package com.example.notification_keeper.service

import android.app.LocaleManager
import android.app.Notification
import android.app.NotificationManager
import android.app.Person
import android.content.Context
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.LocaleList
import android.os.UserHandle
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.AppPreferenceEntity
import com.example.notification_keeper.data.entity.NotificationEntity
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
import org.robolectric.annotation.Config
import org.robolectric.annotation.Implementation
import org.robolectric.annotation.Implements
import org.robolectric.shadows.ShadowLocaleManager
import org.robolectric.shadows.ShadowSystemClock
import java.io.ByteArrayInputStream
import java.io.File
import java.time.Duration
import java.util.Locale

/**
 * The listener as Android calls it: real notifications in, rows of the archive
 * out. The chats are posted the way the apps do it, which is not always the way
 * Android's documentation describes.
 */
@RunWith(RobolectricTestRunner::class)
class NotificationListenerTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private lateinit var listener: NotificationListener

    private val dao get() = AppDatabase.getDatabase(context).notificationDao()

    /** The archive, oldest row first. */
    private val rows: List<NotificationEntity> get() = runBlocking { dao.getAll() }.sortedWith(compareBy({ it.timestamp }, { it.id }))
    private val texts: List<String?> get() = rows.map { it.content }
    private val alerts: List<Notification>
        get() = shadowOf(context.getSystemService(NotificationManager::class.java)).allNotifications

    @Before
    fun start() {
        runBlocking { AppDatabase.getDatabase(context).appPreferenceDao().insert(AppPreferenceEntity(CHAT_APP, true)) }
        listener = Robolectric.buildService(NotificationListener::class.java).create().get()
    }

    @After
    fun stop() = AppDatabase.forget()

    /** One message of a chat; [by] is null for what the phone's owner wrote. */
    private class Line(val at: Long, val by: String?, val text: String, val file: Pair<String, Uri>? = null)

    /** A chat is posted, as one notification with [lines] in it. */
    private fun post(vararg lines: Line, chat: String = "Ayşe", group: String? = null, at: Long = lines.last().at + 100) {
        runBlocking { listener.capture(sbn(lines, chat, group, at), live = true) }
    }

    private fun sbn(lines: Array<out Line>, chat: String, group: String?, at: Long): StatusBarNotification {
        val style = Notification.MessagingStyle(Person.Builder().setName("Siz").build()).setConversationTitle(group)
        for (line in lines) {
            style.addMessage(
                Notification.MessagingStyle.Message(line.text, T0 + line.at, line.by?.let { Person.Builder().setName(it).build() })
                    .apply { line.file?.let { (type, uri) -> setData(type, uri) } }
            )
        }
        val notification = Notification.Builder(context, "chats")
            .setSmallIcon(android.R.drawable.stat_notify_chat)
            .setContentTitle(chat)
            .setCategory(Notification.CATEGORY_MESSAGE)
            .setStyle(style)
            .build()
        @Suppress("DEPRECATION")
        return StatusBarNotification(
            CHAT_APP, CHAT_APP, 1, group ?: chat, 10123, 0, 0, notification, UserHandle.getUserHandleForUid(10123), T0 + at
        )
    }

    @Test
    fun `every message of a burst is kept, and none twice`() {
        post(Line(0, "Ayşe", "Selam"), Line(1_000, "Ayşe", "Müsait misin?"), Line(2_000, "Ayşe", "Bir şey soracağım"))
        post(Line(1_000, "Ayşe", "Müsait misin?"), Line(2_000, "Ayşe", "Bir şey soracağım"), Line(9_000, "Ayşe", "?"))
        assertEquals(listOf("Selam", "Müsait misin?", "Bir şey soracağım", "?"), texts)
        assertEquals(setOf("Ayşe"), rows.map { it.title }.toSet())
    }

    @Test
    fun `a message can bring its app's files, and none of this app's own`() {
        val own = File(context.filesDir, "own").apply { writeText("the archive") }
        fun provider(address: String) = Uri.parse(address).also { uri ->
            shadowOf(context.contentResolver).registerInputStreamSupplier(uri) { ByteArrayInputStream("a file".toByteArray()) }
        }
        val path = Uri.fromFile(own)
        val kept = provider("content://${context.packageName}.kept/files/own")
        val keptAsUser = provider("content://0@${context.packageName}.kept/files/own")
        val theirs = provider("content://$CHAT_APP.provider.media/item/1")
        var at = 0L
        for (uri in listOf(path, kept, keptAsUser, theirs)) for (type in listOf("audio/ogg", "image/jpeg")) {
            post(Line(at, "Ayşe", "$type $uri", type to uri), chat = "Ayşe $at")
            at += 60_000
        }
        assertEquals(8, rows.size)
        for (row in rows) {
            val hasFile = row.attachmentPath != null || row.imagePath != null
            assertEquals(row.content, row.content!!.endsWith("$theirs"), hasFile)
        }
    }

    /** A phone in English, whatever language the app is in. */
    @Implements(LocaleManager::class, minSdk = 33)
    class EnglishPhone : ShadowLocaleManager() {
        @Implementation
        public override fun getSystemLocales() = LocaleList(Locale.US)
    }

    @Test
    @Config(qualifiers = "tr", shadows = [EnglishPhone::class])
    fun `what Android hid is known in the phone's language too`() {
        val hidden = "Sensitive notification content hidden"
        // Android stamps the message with the moment it is read.
        for (read in listOf(0L, 60_000L)) {
            val posted = sbn(arrayOf(Line(read, "SMS", hidden)), "SMS", null, 120_000)
            posted.notification.extras.putCharSequence(Notification.EXTRA_TEXT, hidden)
            posted.notification.`when` = T0
            runBlocking { listener.capture(posted, live = true) }
        }
        assertEquals("not a new one each time it is read", 1, rows.size)
        assertEquals(T0, rows.single().timestamp)
    }

    @Test
    fun `a picture is not taken from a path either`() {
        val own = File(context.filesDir, "own.png").apply { writeText("a kept photo") }
        val notification = Notification.Builder(context, "chats").setSmallIcon(android.R.drawable.stat_notify_chat).build()
        notification.extras.putParcelable(Notification.EXTRA_PICTURE_ICON, Icon.createWithContentUri(Uri.fromFile(own)))
        assertNull(NotificationImageStore(context).capture(notification, null))
    }

    @Test
    fun `an edited message stays one message, and keeps what it said`() {
        post(Line(0, "Ayşe", "Selam"), Line(1_000, "Ayşe", "Sekizde görüşürüz"))
        val id = rows.last().id
        runBlocking { dao.updateStarred(id, true) }
        post(Line(0, "Ayşe", "Selam"), Line(1_000, "Ayşe", "Dokuzda görüşürüz"))
        post(Line(0, "Ayşe", "Selam"), Line(1_000, "Ayşe", "Onda görüşürüz"))
        assertEquals(listOf("Selam", "Onda görüşürüz"), texts)
        val row = rows.last()
        assertEquals(id, row.id)
        assertEquals(listOf("Sekizde görüşürüz", "Dokuzda görüşürüz"), EditHistory.texts(row.earlierText))
        assertTrue(row.isStarred)
        assertTrue("an edit is not a deletion", rows.all { it.recalledAt == null })
        // Edited back to what it said at first.
        post(Line(0, "Ayşe", "Selam"), Line(1_000, "Ayşe", "Sekizde görüşürüz"))
        assertEquals(listOf("Selam", "Sekizde görüşürüz"), texts)
    }

    @Test
    fun `Signal gives an edited message another time`() {
        post(Line(0, "Ayşe", "Selam"), Line(1_000, "Ayşe", "Sekizde"), at = 1_500)
        post(Line(0, "Ayşe", "Selam"), Line(1_400, "Ayşe", "Dokuzda"), at = 20_000)
        assertEquals(listOf("Selam", "Dokuzda"), texts)
        assertEquals("Sekizde", rows.last().earlierText)
        assertTrue(rows.all { it.recalledAt == null })
        // It is known by its new time from now on: deleting it finds it.
        post(Line(0, "Ayşe", "Selam"), at = 30_000)
        assertNotNull(rows.last().recalledAt)
        assertEquals(2, rows.size)
    }

    @Test
    fun `a message that was only late is no edit of the one before it`() {
        // The phone was offline: both were written long before they came.
        post(Line(0, "Ayşe", "Kodun geldi mi?"), at = 1_500_000)
        post(Line(300_000, "Ayşe", "Neyse, buldum"), at = 1_500_200)
        assertEquals(listOf("Kodun geldi mi?", "Neyse, buldum"), texts)
        assertTrue(rows.all { it.earlierText == null && it.recalledAt == null })
        // And one that was deleted when a late one came is still marked.
        post(Line(400_000, "Ayşe", "bir"), Line(500_000, "Ayşe", "iki"), chat = "Can", at = 1_600_000)
        post(Line(400_000, "Ayşe", "bir"), Line(600_000, "Ayşe", "üç"), chat = "Can", at = 1_600_200)
        assertEquals(listOf(false, true, false), rows.drop(2).map { it.recalledAt != null })
    }

    @Test
    fun `an edit in Signal is known although Android missed the message's own post`() {
        // It reached the phone at 1_500, and was only seen when the next one came.
        post(Line(0, "Ayşe", "Selam"), Line(1_000, "Ayşe", "Sekizde"), Line(600_000, "Ayşe", "Tamam mı?"))
        post(Line(0, "Ayşe", "Selam"), Line(1_500, "Ayşe", "Dokuzda"), Line(600_000, "Ayşe", "Tamam mı?"), at = 700_000)
        assertEquals(listOf("Selam", "Dokuzda", "Tamam mı?"), texts)
        assertTrue(rows.all { it.recalledAt == null })
        assertEquals("Sekizde", rows[1].earlierText)
    }

    @Test
    fun `Signal's new time is known for a message that was late, too`() {
        post(Line(0, "Ayşe", "Selam"), Line(1_000, "Ayşe", "Sekizde"), at = 1_500_000)
        post(Line(0, "Ayşe", "Selam"), Line(1_499_000, "Ayşe", "Dokuzda"), at = 1_600_000)
        assertEquals(listOf("Selam", "Dokuzda"), texts)
        assertTrue(rows.all { it.recalledAt == null })
    }

    @Test
    fun `an edited message somebody deleted from the archive comes back as a new one`() {
        post(Line(0, "Ayşe", "Sekizde"))
        runBlocking { dao.deleteById(rows.single().id) }
        post(Line(0, "Ayşe", "Sekizde"))
        assertEquals(emptyList<String>(), texts)
        post(Line(0, "Ayşe", "Dokuzda"))
        assertEquals(listOf("Dokuzda"), texts)
        assertNull(rows.single().earlierText)
    }

    @Test
    fun `in a group, two people's messages of one second are never one edited message`() {
        post(Line(0, "Annem", "Geldim"), Line(1_000, "Babam", "Tamam"), group = "Aile")
        post(Line(0, "Annem", "Geldim"), Line(1_000, "Ayşe", "Ben de"), group = "Aile")
        assertEquals(listOf("Geldim", "Tamam", "Ben de"), texts)
        assertEquals(listOf("Aile: Annem", "Aile: Babam", "Aile: Ayşe"), rows.map { it.title })
    }

    @Test
    fun `a deleted message is marked, not the edited one next to it`() {
        post(Line(0, "Ayşe", "bir"), Line(1_000, "Ayşe", "iki"), Line(2_000, "Ayşe", "üç"))
        post(Line(0, "Ayşe", "bir"), Line(1_000, "Ayşe", "iki!"), at = 9_000)
        assertEquals(listOf("bir", "iki!", "üç"), texts)
        assertEquals(listOf(false, false, true), rows.map { it.recalledAt != null })
        // Signal and WhatsApp write a notice in its place, which is not kept.
        post(Line(0, "Ayşe", "Bu mesaj silindi"), Line(1_000, "Ayşe", "iki!"), at = 10_000)
        assertEquals(listOf("bir", "iki!", "üç"), texts)
        assertEquals(listOf(true, false, true), rows.map { it.recalledAt != null })
    }

    @Test
    fun `an answer typed into the notification is the owner's own`() {
        context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE).edit()
            .putStringSet("priority_keywords", setOf("toplantı")).commit()
        post(Line(0, "Ayşe", "Neredesin?"))
        post(Line(0, "Ayşe", "Neredesin?"), Line(5_000, null, "Toplantıdayım, kodum 482913"))
        val (hers, mine) = rows
        assertFalse(hers.isOwn || hers.isRead)
        assertTrue(mine.isOwn && mine.isRead)
        assertFalse(mine.isPriorityFlagged)
        assertEquals(hers.title, mine.title)
        assertEquals("nobody is told of what they wrote themselves", 0, alerts.size)
        // The same word from somebody else is news.
        post(Line(0, "Ayşe", "Neredesin?"), Line(5_000, null, "Toplantıdayım, kodum 482913"), Line(9_000, "Ayşe", "Toplantı kaçta bitiyor?"))
        assertTrue(rows.last().isPriorityFlagged)
        assertEquals(1, alerts.size)
    }

    @Test
    fun `an answer is kept when more messages came after it`() {
        post(Line(0, "Ayşe", "Neredesin?"), Line(5_000, null, "Yoldayım"), Line(6_000, "Ayşe", "Tamam"))
        assertEquals(listOf("Neredesin?", "Yoldayım", "Tamam"), texts)
        assertEquals(listOf(false, true, false), rows.map { it.isOwn })
        // Not deleted by its sender when it leaves the notification.
        post(Line(0, "Ayşe", "Neredesin?"), Line(6_000, "Ayşe", "Tamam"), at = 7_000)
        assertTrue(rows.all { it.recalledAt == null })
    }

    @Test
    fun `where nobody is ever named, nobody is the owner`() {
        post(Line(0, null, "Kodunuz 482913"))
        assertFalse(rows.single().isOwn || rows.single().isRead)
        assertEquals("482913", rows.single().extractedCode)
        assertEquals(1, alerts.size)
    }

    @Test
    fun `a sender without a name is not the owner`() {
        // Telegram does that now and then.
        post(Line(0, "Ayşe", "Selam"))
        post(Line(0, "Ayşe", "Selam"), Line(1_000, "", "Yeni mesaj"))
        assertFalse(rows.last().isOwn || rows.last().isRead)
        assertNull(rows.last().messagingUser)
    }

    @Test
    fun `a code corrected by an edit is the new code`() {
        post(Line(0, "Banka", "Kodunuz 111222"), chat = "Banka")
        runBlocking {
            dao.shredCode(rows.single().id, "Banka", "Kodunuz ••••••", null)
        }
        post(Line(0, "Banka", "Kodunuz 333444"), chat = "Banka")
        val row = rows.single()
        assertEquals("333444", row.extractedCode)
        assertFalse("the new one has to be shredded in its turn", row.codeShredded)
        assertEquals("Kodunuz ••••••", row.earlierText)
    }

    @Test
    fun `after a restart of the app nothing is taken twice, and an edit is still one`() {
        post(Line(0, "Ayşe", "Selam"), Line(1_000, "Ayşe", "Sekizde"))
        listener = Robolectric.buildService(NotificationListener::class.java).create().get()
        post(Line(0, "Ayşe", "Selam"), Line(1_000, "Ayşe", "Sekizde"))
        assertEquals(listOf("Selam", "Sekizde"), texts)
        listener = Robolectric.buildService(NotificationListener::class.java).create().get()
        post(Line(0, "Ayşe", "Selam"), Line(1_000, "Ayşe", "Dokuzda"), at = 9_000)
        assertEquals(listOf("Selam", "Dokuzda"), texts)
        assertEquals("Sekizde", rows.last().earlierText)
    }

    private val apps get() = AppDatabase.getDatabase(context).appPreferenceDao()

    @Test
    fun `what came during a pause stays out after it`() {
        post(Line(0, "Ayşe", "Selam"))
        runBlocking { apps.pause(CHAT_APP, T0 + 10_000, until = T0 + 60_000) }
        post(Line(0, "Ayşe", "Selam"), Line(20_000, "Ayşe", "Özel bir şey"))
        // Android hands over what is still showing when the app is opened again.
        post(Line(0, "Ayşe", "Selam"), Line(20_000, "Ayşe", "Özel bir şey"), at = 20_100)
        assertEquals(listOf("Selam"), texts)
        post(Line(0, "Ayşe", "Selam"), Line(20_000, "Ayşe", "Özel bir şey"), Line(70_000, "Ayşe", "Neyse"))
        assertEquals(listOf("Selam", "Neyse"), texts)
    }

    @Test
    fun `a pause the listener slept through holds just the same`() {
        runBlocking {
            apps.pause(CHAT_APP, T0 + 10_000, until = T0 + 60_000)
            // Ended early, by hand.
            apps.resume(CHAT_APP, T0 + 30_000)
        }
        post(Line(20_000, "Ayşe", "Özel bir şey"), at = 20_100)
        assertEquals("posted before it was ended", emptyList<String>(), texts)
        post(Line(5_000, "Mehmet", "Duraklatmadan önce"), chat = "Mehmet", at = 5_100)
        post(Line(40_000, "Can", "Bitirildikten sonra"), chat = "Can", at = 40_100)
        assertEquals(listOf("Duraklatmadan önce", "Bitirildikten sonra"), texts)
    }

    @Test
    fun `what was written during a pause stays out, whenever it is posted`() {
        post(Line(0, "Ayşe", "Selam"))
        runBlocking { apps.pause(CHAT_APP, T0 + 10_000, until = T0 + 60_000) }
        // Nothing reached the listener until the pause was over.
        post(Line(0, "Ayşe", "Selam"), Line(20_000, "Ayşe", "Özel bir şey"), Line(70_000, "Ayşe", "Neyse"))
        post(Line(0, "Ayşe", "Selam"), Line(20_000, "Ayşe", "Özel bir şey!"), Line(70_000, "Ayşe", "Neyse"), at = 80_000)
        assertEquals(listOf("Selam", "Neyse"), texts)
        assertTrue(rows.all { it.recalledAt == null })
    }

    @Test
    fun `what comes after a pause is kept, by whatever clock it was written`() {
        runBlocking { apps.pause(CHAT_APP, T0 + 10_000, until = T0 + 60_000) }
        // The phone was offline, or its clock is fast.
        post(Line(50_000, "Ayşe", "Geldin mi?"), at = 65_000)
        post(Line(50_000, "Ayşe", "Geldin mi?"), Line(55_000, "Ayşe", "Bekliyorum"), at = 66_000)
        assertEquals(listOf("Geldin mi?", "Bekliyorum"), texts)
    }

    @Test
    fun `a message edited during a pause is still the same one`() {
        post(Line(0, "Ayşe", "bir"), Line(1_000, "Ayşe", "iki"), Line(2_000, "Ayşe", "üç"))
        runBlocking { apps.pause(CHAT_APP, T0 + 10_000, until = T0 + 60_000) }
        post(Line(0, "Ayşe", "bir"), Line(1_000, "Ayşe", "iki!"), Line(2_000, "Ayşe", "üç!"), at = 20_000)
        assertEquals("nothing is saved meanwhile", listOf("bir", "iki", "üç"), texts)
        post(Line(0, "Ayşe", "bir"), Line(2_000, "Ayşe", "üç!"), at = 30_000)
        assertEquals(listOf(false, true, false), rows.map { it.recalledAt != null })
        post(Line(0, "Ayşe", "bir"), Line(2_000, "Ayşe", "üç!!"), at = 40_000)
        post(Line(0, "Ayşe", "bir"), Line(2_000, "Ayşe", "üç!!"), Line(70_000, "Ayşe", "dört"))
        assertEquals("what it said meanwhile stays out", listOf("bir", "iki", "üç", "dört"), texts)
        post(Line(0, "Ayşe", "bir"), Line(2_000, "Ayşe", "son"), Line(70_000, "Ayşe", "dört"), at = 80_000)
        assertEquals(listOf("bir", "iki", "son", "dört"), texts)
        assertEquals("üç", rows[2].earlierText)
        post(Line(0, "Ayşe", "bir"), Line(70_000, "Ayşe", "dört"), at = 90_000)
        assertEquals(listOf(false, true, true, false), rows.map { it.recalledAt != null })
    }

    @Test
    fun `an edit from a pause stays out after its notification went away, too`() {
        post(Line(0, "Ayşe", "bir"), Line(1_000, "Ayşe", "iki"))
        runBlocking { apps.pause(CHAT_APP, T0 + 10_000, until = T0 + 60_000) }
        val edited = arrayOf(Line(0, "Ayşe", "bir"), Line(1_000, "Ayşe", "iki!"))
        post(*edited, at = 20_000)
        listener.onNotificationRemoved(sbn(edited, "Ayşe", null, 20_000), null, NotificationListenerService.REASON_CANCEL)
        post(*edited, Line(70_000, "Ayşe", "üç"))
        assertEquals(listOf("bir", "iki", "üç"), texts)
        post(Line(0, "Ayşe", "bir"), Line(70_000, "Ayşe", "üç"), at = 80_000)
        assertEquals(listOf(false, true, false), rows.map { it.recalledAt != null })
    }

    @Test
    fun `during a pause, what was kept before is still marked when it is deleted`() {
        post(Line(0, "Ayşe", "bir"), Line(1_000, "Ayşe", "iki"))
        runBlocking { apps.pause(CHAT_APP, T0 + 2_000, until = T0 + 60_000) }
        post(Line(0, "Ayşe", "bir"), at = 5_000)
        assertEquals(listOf(false, true), rows.map { it.recalledAt != null })
        assertEquals("it is quiet about it", 0, alerts.size)
    }

    @Test
    fun `during a pause, a message its app takes back raises no alert either`() {
        // The other test that opens the chat app is over for more than a minute.
        ShadowSystemClock.advanceBy(Duration.ofMinutes(2))
        val now = System.currentTimeMillis()
        val sbn = sbn(arrayOf(Line(now - T0, "Ayşe", "Selam")), "Ayşe", null, now - T0)
        runBlocking {
            listener.capture(sbn, live = true)
            apps.pause(CHAT_APP, now, until = now + 60_000)
        }
        listener.onNotificationRemoved(sbn, null, NotificationListenerService.REASON_APP_CANCEL)
        for (i in 1..40) if (rows.single().recalledAt == null) Thread.sleep(25)
        assertTrue(rows.single().recalledAt != null)
        Thread.sleep(200)
        assertEquals(0, alerts.size)
    }

    @Test
    fun `pausing an app does not switch it on, and a pause can be made longer`() = runBlocking {
        apps.pause("com.example.off", now = 1_000, until = 5_000)
        assertFalse(apps.get("com.example.off")!!.isMonitored)
        apps.pause("com.example.off", now = 3_000, until = 9_000)
        val app = apps.get("com.example.off")!!
        val now = 5_000L
        assertEquals(listOf(false, true, true, false), listOf(999L, 1_000L, 8_999L, 9_000L).map { app.isPausedAt(it, now) })
        assertTrue("the clock was set back", app.isPausedAt(500, now = 500))
        // A new one once the last is over leaves the time between them alone.
        apps.pause("com.example.off", now = 20_000, until = 30_000)
        assertFalse(apps.get("com.example.off")!!.isPausedAt(15_000, now = 21_000))
    }

    @Test
    fun `a chat read in its app right after going there was not deleted`() {
        val now = System.currentTimeMillis()
        fun withdrawn(chat: String): Boolean {
            val sbn = sbn(arrayOf(Line(now - T0, chat, "Selam")), chat, null, now - T0)
            runBlocking { listener.capture(sbn, live = true) }
            listener.onNotificationRemoved(sbn, null, NotificationListenerService.REASON_APP_CANCEL)
            for (i in 1..40) {
                if (rows.last { it.title == chat }.recalledAt != null) return true
                Thread.sleep(25)
            }
            return false
        }
        assertTrue(withdrawn("Ayşe"))
        for (i in 1..40) if (alerts.isEmpty()) Thread.sleep(25)
        assertEquals(1, alerts.size)
        NotificationListener.onAppOpened(CHAT_APP)
        assertFalse(withdrawn("Mehmet"))
    }

    private companion object {
        const val CHAT_APP = "com.example.chat"

        /** The clock of these tests starts here: 14 November 2023. */
        const val T0 = 1_700_000_000_000L
    }
}
