package com.example.notification_keeper.service

import android.app.NotificationManager
import android.content.ComponentName
import android.content.Context
import android.os.UserHandle
import android.provider.Settings
import android.service.notification.StatusBarNotification
import com.example.notification_keeper.data.database.AppDatabase
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf

/** The notification the app sends itself. What Android does in between is done here by hand. */
@RunWith(RobolectricTestRunner::class)
class SelfTestTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private val manager get() = context.getSystemService(NotificationManager::class.java)

    @After
    fun stop() = AppDatabase.forget()

    private fun allowAccess() = Settings.Secure.putString(
        context.contentResolver, "enabled_notification_listeners",
        ComponentName(context, NotificationListener::class.java).flattenToString(),
    )

    @Test
    fun `it arrives by the listener, is not kept, and does not stay in the shade`() = runBlocking {
        allowAccess()
        val listener = Robolectric.buildService(NotificationListener::class.java).create().get()
        val test = async(Dispatchers.Default) { SelfTest.run(context) }
        withTimeout(10_000) { while (manager.activeNotifications.isEmpty()) delay(10) }
        val sent = manager.activeNotifications.single()
        @Suppress("DEPRECATION")
        listener.onNotificationPosted(
            StatusBarNotification(
                context.packageName, context.packageName, sent.id, sent.tag, 10123, 0, 0, sent.notification,
                UserHandle.getUserHandleForUid(10123), System.currentTimeMillis(),
            )
        )
        val result = test.await()
        assertEquals(SelfTest.Outcome.ARRIVED, result.outcome)
        assertNotNull(result.tookMs)
        assertEquals(0, manager.activeNotifications.size)
        assertTrue(AppDatabase.getDatabase(context).notificationDao().getAll().isEmpty())
    }

    @Test
    fun `it is lost when nothing comes back, and is taken away all the same`() = runBlocking {
        allowAccess()
        assertEquals(SelfTest.Outcome.LOST, SelfTest.run(context, patienceMs = 50).outcome)
        assertEquals(0, manager.activeNotifications.size)
    }

    @Test
    fun `it says when it cannot be tried`() = runBlocking {
        // Empty, as it is once access was taken back: what never was there, AndroidX does not notice.
        Settings.Secure.putString(context.contentResolver, "enabled_notification_listeners", "")
        assertEquals(SelfTest.Outcome.NO_ACCESS, SelfTest.run(context, patienceMs = 50).outcome)
        allowAccess()
        shadowOf(manager).setNotificationsEnabled(false)
        assertEquals(SelfTest.Outcome.NOT_ALLOWED, SelfTest.run(context, patienceMs = 50).outcome)
    }
}
