package com.example.notification_keeper.service

import android.app.Application
import android.app.NotificationChannel
import android.app.NotificationManager
import android.graphics.Color
import android.media.AudioAttributes
import android.net.Uri
import androidx.core.graphics.drawable.toBitmap
import com.example.notification_keeper.app.R
import com.example.notification_keeper.backup.BackupTrouble
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
class AlertChannelTest {
    private val context: Application = RuntimeEnvironment.getApplication()
    private val manager = context.getSystemService(NotificationManager::class.java)
    private fun of(channel: AlertChannel): NotificationChannel = manager.getNotificationChannel(channel.id)

    @Test
    fun `a code, a call and the rest each have a sound of their own`() {
        for (channel in AlertChannel.entries) assertEquals(channel.id, channel.builder(context).build().channelId)
        fun sound(channel: AlertChannel) = of(channel).sound.toString()
        val raw = "android.resource://${context.packageName}/raw"
        assertEquals("$raw/chime_code", sound(AlertChannel.CODES))
        assertEquals("$raw/chime_code", sound(AlertChannel.BRIDGE_CODES))
        assertEquals("$raw/chime_call", sound(AlertChannel.BRIDGE_CALLS))
        for (channel in listOf(AlertChannel.ALERTS, AlertChannel.BRIDGE, AlertChannel.REMINDERS, AlertChannel.DIGEST)) {
            assertEquals("$raw/chime_note", sound(channel))
        }
        // As loud as the phone rings, not as loud as a message.
        assertEquals(AudioAttributes.USAGE_NOTIFICATION_RINGTONE, of(AlertChannel.BRIDGE_CALLS).audioAttributes.usage)
        assertEquals(AudioAttributes.USAGE_NOTIFICATION, of(AlertChannel.BRIDGE_CODES).audioAttributes.usage)
        assertEquals(NotificationManager.IMPORTANCE_DEFAULT, of(AlertChannel.DIGEST).importance)
    }

    @Test
    fun `every notification shows the logo, and its shape where Android takes only that`() {
        BackupTrouble.tell(context)
        val shown = AlertChannel.entries.map { it.builder(context).build() } + shadowOf(manager).allNotifications.single()
        for (notification in shown) {
            assertEquals(R.drawable.ic_notification, notification.smallIcon.resId)
            assertEquals(R.mipmap.ic_launcher, notification.getLargeIcon().resId)
        }
        // Open at the corners: a picture that is filled to its edges becomes a white square.
        val shape = context.getDrawable(R.drawable.ic_notification)!!.toBitmap(96, 96)
        for ((x, y) in listOf(1 to 1, 94 to 1, 1 to 94, 94 to 94)) assertEquals(0, Color.alpha(shape.getPixel(x, y)))
    }

    @Test
    fun `the sounds are there, short, and in a form that every phone plays`() {
        for ((sound, longest) in listOf(R.raw.chime_code to 2.0, R.raw.chime_note to 1.5, R.raw.chime_call to 4.0)) {
            val bytes = context.resources.openRawResource(sound).use { it.readBytes() }
            assertEquals("RIFF", String(bytes, 0, 4, Charsets.US_ASCII))
            assertTrue("${(bytes.size - 44) / 88_200.0}", (bytes.size - 44) / 88_200.0 in .5..longest)
            fun sample(at: Int) = (bytes[at].toInt() and 0xff) or (bytes[at + 1].toInt() shl 8)
            val peak = (44 until bytes.size step 2).maxOf { kotlin.math.abs(sample(it)) }
            assertTrue("it neither clips nor whispers: $peak", peak in 15_000..30_000)
            assertTrue("it does not click", kotlin.math.abs(sample(44)) < 100 && kotlin.math.abs(sample(bytes.size - 2)) < 100)
        }
    }

    @Test
    fun `what the owner had set for the old alerts holds for the new ones`() {
        val own = Uri.parse("content://media/own")
        manager.createNotificationChannel(NotificationChannel("instant_alerts", "old", NotificationManager.IMPORTANCE_LOW))
        manager.createNotificationChannel(
            NotificationChannel("bridge", "old", NotificationManager.IMPORTANCE_HIGH).apply { setSound(own, audioAttributes) }
        )
        manager.createNotificationChannel(
            NotificationChannel("reminders", "old", NotificationManager.IMPORTANCE_HIGH).apply { setSound(null, null) }
        )
        AlertChannel.ALERTS.prepare(context)
        AlertChannel.BRIDGE_CALLS.prepare(context)
        AlertChannel.REMINDERS.prepare(context)
        assertEquals(NotificationManager.IMPORTANCE_LOW, of(AlertChannel.ALERTS).importance)
        assertEquals("both that come from it", NotificationManager.IMPORTANCE_LOW, of(AlertChannel.CODES).importance)
        for (channel in listOf(AlertChannel.BRIDGE, AlertChannel.BRIDGE_CODES, AlertChannel.BRIDGE_CALLS)) assertEquals(own, of(channel).sound)
        assertNull("none is a choice too", of(AlertChannel.REMINDERS).sound)
        for (old in listOf("instant_alerts", "bridge", "reminders")) assertNull(manager.getNotificationChannel(old))
        // Nothing else was touched, and a second time changes nothing.
        assertNull(manager.getNotificationChannel(AlertChannel.DIGEST.id))
        AlertChannel.CODES.prepare(context)
        assertNotNull(of(AlertChannel.CODES))
    }

    @Test
    fun `an alert is heard although an earlier one is still in the shade`() {
        // Android 16 mutes what it gathers by itself: seen on the emulator, where only the first code made a sound.
        for (channel in AlertChannel.entries) assertEquals(channel.id, channel.builder(context).build().group)
    }

    @Test
    @Config(sdk = [25])
    fun `before Android 8 the sound goes with the notification`() {
        @Suppress("DEPRECATION")
        val sound = AlertChannel.CODES.builder(context).build().sound
        assertEquals("android.resource://${context.packageName}/raw/chime_code", sound.toString())
    }
}
