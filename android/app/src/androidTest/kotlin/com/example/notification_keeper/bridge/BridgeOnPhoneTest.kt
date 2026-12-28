package com.example.notification_keeper.bridge

import android.app.NotificationManager
import android.content.Context
import android.content.ContextWrapper
import android.provider.Telephony
import android.util.Log
import androidx.room.Room
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.example.notification_keeper.app.BuildConfig
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.AppPreferenceEntity
import com.example.notification_keeper.service.AlertChannel
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test
import org.junit.runner.RunWith
import javax.crypto.SecretKey
import javax.crypto.spec.SecretKeySpec

/**
 * This phone, really paired over a server, with SMS, calls and notifications that
 * somebody sends it meanwhile (supabase/README.md says how). The other phone is
 * played by the test itself, with its keys in memory.
 *
 *     adb shell am instrument -w -e bridge 482913 -e class ...BridgeOnPhoneTest ...
 */
@RunWith(AndroidJUnit4::class)
class BridgeOnPhoneTest {
    private val context = InstrumentationRegistry.getInstrumentation().targetContext

    private class MemoryVault : KeyVault {
        override var sendKey: SecretKey? = null
        override var receiveKey: SecretKey? = null
        override val ownKey: SecretKey = SecretKeySpec(ByteArray(32) { 7 }, "AES")
        override fun keep(sendKey: ByteArray, receiveKey: ByteArray) {
            this.sendKey = SecretKeySpec(sendKey, "AES")
            this.receiveKey = SecretKeySpec(receiveKey, "AES")
        }
        override fun forget() {
            sendKey = null
            receiveKey = null
        }
    }

    @Test
    fun smsCallsAndNotificationsReachTheOtherPhoneAndItsOwnComeHere() = runBlocking {
        // The code that the SMS will carry: one that no earlier SMS had.
        val code = InstrumentationRegistry.getArguments().getString("bridge")
        assumeTrue(code != null)
        val bridge = Bridge.of(context)!!
        bridge.pairing.leave()
        bridge.store.choice = Choice(apps = setOf("com.android.shell"))
        bridge.store.describe { PhoneStatus("Evdeki Cihaz") }
        // The SMS app is watched as well: the same SMS is seen twice.
        for (app in listOf("com.android.shell", Telephony.Sms.getDefaultSmsPackage(context))) {
            AppDatabase.getDatabase(context).appPreferenceDao().insert(AppPreferenceEntity(app, true))
        }

        // The other phone, whose own notes stay out of this one's way.
        val elsewhere = object : ContextWrapper(context) {
            override fun getApplicationContext(): Context = this
            override fun getSharedPreferences(name: String, mode: Int) = super.getSharedPreferences("other.$name", mode)
        }
        val vault = MemoryVault()
        val store = BridgeStore(elsewhere, vault)
        val server = SupabaseServer(BuildConfig.BRIDGE_URL, "key", store)
        val pairing = Pairing(server, store, vault)
        val database = Room.inMemoryDatabaseBuilder(context, AppDatabase::class.java).build()
        val inbox = mutableListOf<RemoteEvent>()
        val other = Courier(server, store, vault, pairing, { database.bridgeDao() }) { _, event ->
            Log.i(TAG, "arrived: $event")
            inbox += event
        }

        pairing.leave()
        val waiting = bridge.pairing.offer() as Pairing.State.Waiting
        pairing.join(waiting.code)
        assertEquals(bridge.pairing.state(), pairing.state())
        bridge.pairing.confirm()
        assertTrue(pairing.confirm() is Pairing.State.Paired)
        assertTrue(bridge.pairing.state() is Pairing.State.Paired)
        bridge.sync()
        Log.i(TAG, "ready")

        suspend fun until(what: String, met: suspend () -> Boolean) {
            withTimeout(90_000) {
                while (!met()) {
                    other.fetch()
                    delay(300)
                }
            }
            Log.i(TAG, "done: $what")
        }
        until("an SMS with its code") { inbox.any { it is RemoteEvent.Sms && code!! in it.text } }
        until("a call that was missed") { inbox.any { it is RemoteEvent.Call && it.state == RemoteEvent.Call.State.MISSED && it.who != null } }
        until("a notification") { inbox.any { it is RemoteEvent.Note && it.app == "com.android.shell" } }
        assertEquals("the SMS goes once", 1, inbox.count { it is RemoteEvent.Sms && code!! in it.text })

        other.put(RemoteEvent.Sms("com.google.android.apps.messaging", "Banka", "Doğrulama kodunuz: 771204", System.currentTimeMillis()))
        other.deliver()
        // Nobody asks for it here but the service.
        until("a code on this phone") {
            context.getSystemService(NotificationManager::class.java).activeNotifications.any {
                it.notification.channelId == AlertChannel.BRIDGE_CODES.id && "771204" in it.notification.extras.getString("android.title").orEmpty()
            }
        }
        delay(3_000)
        other.fetch()
        assertTrue("it does not come back", inbox.none { "771204" in it.toString() })
    }

    private companion object {
        const val TAG = "BridgeOnPhone"
    }
}
