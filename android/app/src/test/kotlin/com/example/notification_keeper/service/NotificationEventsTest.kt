package com.example.notification_keeper.service

import android.app.Notification
import android.app.Person
import android.content.Context
import android.net.Uri
import android.os.Looper
import android.os.UserHandle
import android.service.notification.StatusBarNotification
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.AppPreferenceEntity
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.media.FileStore
import com.example.notification_keeper.media.KeptFiles
import com.example.notification_keeper.worker.CodeShredder
import io.flutter.plugin.common.EventChannel
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import java.io.ByteArrayInputStream

/** The open app is told which rows changed, so that it need not read the whole archive for one of them. */
@RunWith(RobolectricTestRunner::class)
class NotificationEventsTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private val dao get() = AppDatabase.getDatabase(context).notificationDao()
    private val prefs = context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE)
    private lateinit var listener: NotificationListener
    private val told = mutableListOf<Any?>()

    @Before
    fun start() {
        runBlocking { AppDatabase.getDatabase(context).appPreferenceDao().insert(AppPreferenceEntity(CHAT_APP, true)) }
        listener = Robolectric.buildService(NotificationListener::class.java).create().get()
        NotificationEvents.streamHandler.onListen(null, object : EventChannel.EventSink {
            override fun success(event: Any?) { told += event }
            override fun error(code: String?, message: String?, details: Any?) = Unit
            override fun endOfStream() = Unit
        })
    }

    @After
    fun stop() {
        NotificationEvents.streamHandler.onCancel(null)
        AppDatabase.forget()
    }

    /** What was told since the last time this was asked. */
    private fun news(): List<Pair<Any?, Any?>> {
        shadowOf(Looper.getMainLooper()).idle()
        return told.map { (it as Map<*, *>).let { e -> e["event"] to e["ids"] } }.also { told.clear() }
    }

    private fun post(vararg lines: Pair<String, Uri?>?) {
        val style = Notification.MessagingStyle(Person.Builder().setName("Siz").build())
        lines.forEachIndexed { i, line ->
            val (text, file) = line ?: return@forEachIndexed
            style.addMessage(
                Notification.MessagingStyle.Message(text, T0 + i * 1_000, Person.Builder().setName("Ayşe").build())
                    .apply { file?.let { setData("audio/ogg", it) } }
            )
        }
        val notification = Notification.Builder(context, "chats").setSmallIcon(android.R.drawable.stat_notify_chat)
            .setContentTitle("Ayşe").setCategory(Notification.CATEGORY_MESSAGE).setStyle(style).build()
        @Suppress("DEPRECATION")
        val sbn = StatusBarNotification(
            CHAT_APP, CHAT_APP, 1, "Ayşe", 10123, 0, 0, notification, UserHandle.getUserHandleForUid(10123), T0 + lines.size * 1_000
        )
        runBlocking { listener.capture(sbn, live = true) }
    }

    private fun ids(vararg texts: String) = runBlocking { dao.getAll() }.let { rows -> texts.map { t -> rows.single { it.content == t }.id } }

    private fun row(text: String, code: String? = null) = NotificationEntity(
        packageName = CHAT_APP, title = "Ayşe", content = text, subText = null, timestamp = T0, category = "msg",
        groupKey = null, isGroupSummary = false, messagingUser = "Ayşe", isOtp = code != null, extractedCode = code,
    )

    @Test
    fun `what arrives and what is edited is named`() {
        post("bir" to null, "iki" to null, "üç" to null)
        assertEquals(listOf("posted" to ids("bir", "iki", "üç")), news())
        post("bir" to null, "iki buçuk" to null, "üç" to null)
        assertEquals(listOf("updated" to ids("iki buçuk")), news())
    }

    @Test
    fun `a deleted message is named`() {
        // Gone from the middle of the chat, each at its own time.
        post("bir" to null, "iki" to null, "üç" to null)
        news()
        post("bir" to null, null, "üç" to null)
        assertEquals(listOf("recalled" to ids("iki")), news())
    }

    @Test
    fun `so is the one whose file came`() {
        val uri = Uri.parse("content://$CHAT_APP.provider.media/item/1")
        shadowOf(context.contentResolver).registerInputStreamSupplier(uri) { ByteArrayInputStream("a voice".toByteArray()) }
        post("🎤 Sesli mesaj" to uri)
        val id = ids("🎤 Sesli mesaj")
        assertEquals(listOf("posted" to id, "updated" to id), news())
    }

    @Test
    fun `codes that were shredded are named`() = runBlocking {
        dao.insert(row("Selam"))
        val code = dao.insert(row("Kodunuz 482913", "482913"))
        assertEquals(1, CodeShredder.shredAll(context))
        assertEquals(listOf("updated" to listOf(code)), news())
    }

    @Test
    fun `and messages whose files went to make room`() = runBlocking {
        prefs.edit().putInt(KeptFiles.PREF_LIMIT_MB, 1).commit()
        val ids = (1..4).map { i ->
            dao.insert(row("🎥 $i").copy(timestamp = T0 + i)).also {
                dao.attachFile(it, FileStore(context).save(ByteArrayInputStream(ByteArray(340_000)), "a.mp4")!!, "video/mp4", null)
            }
        }
        assertEquals(1, KeptFiles.makeRoom(context))
        assertEquals(listOf("updated" to listOf(ids.first())), news())
        assertEquals(0, KeptFiles.makeRoom(context))
        assertEquals("nothing went, nothing to tell", emptyList<Any>(), news())
    }

    @Test
    fun `without rows it says so, and the app reads everything`() {
        NotificationEvents.emit(NotificationEvents.UPDATED)
        assertEquals(listOf("updated" to null), news())
    }

    private companion object {
        const val CHAT_APP = "com.example.chat"
        const val T0 = 1_700_000_000_000L
    }
}
