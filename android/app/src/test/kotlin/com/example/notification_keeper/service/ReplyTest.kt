package com.example.notification_keeper.service

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.RemoteInput
import android.content.Context
import android.content.Intent
import android.os.UserHandle
import android.service.notification.StatusBarNotification
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.AppPreferenceEntity
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf

/** Answering a kept message through the notification it came with. */
@RunWith(RobolectricTestRunner::class)
class ReplyTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private lateinit var listener: NotificationListener
    private var showing = listOf<StatusBarNotification>()

    @Before
    fun start() {
        runBlocking { AppDatabase.getDatabase(context).appPreferenceDao().insert(AppPreferenceEntity(CHAT, true)) }
        listener = Robolectric.buildService(NotificationListener::class.java).create().get()
        listener.showing = { showing.toTypedArray() }
        NotificationListener.instance = listener
    }

    @After
    fun stop() {
        NotificationListener.instance = null
        AppDatabase.forget()
    }

    private fun chat(sender: String, text: String, canAnswer: Boolean): StatusBarNotification {
        val notification = Notification.Builder(context, "chat").setSmallIcon(android.R.drawable.ic_menu_send)
            .setContentTitle(sender).setContentText(text)
        val target = PendingIntent.getBroadcast(context, sender.hashCode(), Intent("answer.$sender"), PendingIntent.FLAG_MUTABLE)
        notification.addAction(Notification.Action.Builder(null, "Okundu", target).build())
        if (canAnswer) {
            notification.addAction(
                Notification.Action.Builder(null, "Yanıtla", target).addRemoteInput(RemoteInput.Builder("reply").build()).build()
            )
        }
        val user = UserHandle.getUserHandleForUid(10123)
        @Suppress("DEPRECATION")
        return StatusBarNotification(CHAT, CHAT, sender.hashCode(), null, 10123, 0, 0, notification.build(), user, T0)
    }

    private fun keep(sbn: StatusBarNotification) = runBlocking {
        listener.capture(sbn, live = true)
        AppDatabase.getDatabase(context).notificationDao().getAll().first { it.title == sbn.notification.extras.getString(Notification.EXTRA_TITLE) }
    }

    @Test
    fun `an answer goes to the chat it is for`() {
        val ayse = chat("Ayşe", "Geliyor musun?", canAnswer = true)
        val mehmet = chat("Mehmet", "Selam", canAnswer = true)
        showing = listOf(mehmet, ayse)
        val row = keep(ayse)
        keep(mehmet)
        assertTrue(NotificationListener.canReply(row))
        assertTrue(NotificationListener.reply(context, row, "Evet"))
        val sent = shadowOf(RuntimeEnvironment.getApplication()).broadcastIntents.single { it.action?.startsWith("answer.") == true }
        assertEquals("answer.Ayşe", sent.action)
        assertEquals("Evet", RemoteInput.getResultsFromIntent(sent).getCharSequence("reply"))
    }

    @Test
    fun `there is no answering what is gone, or takes none`() {
        val row = keep(chat("Ayşe", "Geliyor musun?", canAnswer = true))
        assertFalse(NotificationListener.canReply(row))
        assertFalse(NotificationListener.reply(context, row, "Evet"))
        val shop = chat("Mağaza", "İndirim", canAnswer = false)
        showing = listOf(shop)
        assertFalse(NotificationListener.canReply(keep(shop)))
    }

    private companion object {
        const val CHAT = "com.example.chat"
        const val T0 = 1_800_000_000_000L
    }
}
