package com.example.notification_keeper.bridge

import android.Manifest
import android.app.AlarmManager
import android.app.Application
import android.app.Notification
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.BatteryManager
import android.os.Looper
import android.os.PowerManager
import android.os.UserHandle
import android.service.notification.StatusBarNotification
import android.telephony.TelephonyManager
import androidx.work.Configuration
import androidx.work.WorkManager
import com.example.notification_keeper.app.R
import com.example.notification_keeper.bridge.RemoteEvent.Call.State
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.AppPreferenceEntity
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.service.NotificationListener
import com.example.notification_keeper.widget.NotificationWidgetProvider
import com.example.notification_keeper.worker.CodeShredder
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf

/** This phone with everything it has, and another one that only keeps what reaches it. */
@RunWith(RobolectricTestRunner::class)
class BridgeTest {
    private val context: Application = RuntimeEnvironment.getApplication()
    private val server = MemoryServer()
    private val other = Phone("other") { server.phone("join") }
    private val vault = MemoryVault()
    private val store = BridgeStore(context, vault)
    private lateinit var bridge: Bridge

    private val prefs = context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE)
    private val rows get() = runBlocking { AppDatabase.getDatabase(context).notificationDao().getAll() }.sortedBy { it.id }
    private val alerts: List<Notification>
        get() = shadowOf(context.getSystemService(NotificationManager::class.java)).allNotifications.filter { it.channelId.startsWith("bridge_") && it.channelId != "bridge_service" }
    private val now = System.currentTimeMillis()

    private fun Notification.title() = extras.getCharSequence(Notification.EXTRA_TITLE).toString()
    private fun Notification.text() = extras.getCharSequence(Notification.EXTRA_TEXT).toString()

    @Before
    fun paired() = runBlocking {
        // It lives as long as the process.
        CallReceiver.tracker.idle()
        if (!WorkManager.isInitialized()) WorkManager.initialize(context, Configuration.Builder().build())
        bridge = Bridge(context, server.phone("offer"), store, vault)
        Bridge.use(bridge)
        val waiting = bridge.pairing.offer() as Pairing.State.Waiting
        other.pairing.join(waiting.code)
        bridge.pairing.state()
        other.pairing.state()
        other.store.self = PhoneStatus("Evdeki Cihaz")
        bridge.pairing.confirm()
        other.pairing.confirm()
        other.pairing.checkIn()
        bridge.pairing.state()
        Unit
    }

    @After
    fun stop() {
        Bridge.use(null)
        AppDatabase.forget()
    }

    private fun arrives(vararg events: RemoteEvent) = runBlocking {
        for (event in events) {
            other.now++
            other.courier.put(event)
        }
        other.courier.deliver()
        bridge.courier.fetch()
    }

    private fun sent(): List<RemoteEvent> = runBlocking {
        bridge.courier.deliver()
        other.courier.fetch()
        other.inbox.toList().also { other.inbox.clear() }
    }

    private fun row(app: String, title: String?, text: String?, at: Long = System.currentTimeMillis()) = NotificationEntity(
        packageName = app, title = title, content = text, subText = null, timestamp = at, category = null,
        groupKey = null, isGroupSummary = false, messagingUser = null,
    )

    // --- What arrives ---

    @Test
    fun `a code from the other phone is kept, shown, and one tap from the clipboard`() {
        arrives(RemoteEvent.Sms("com.sms", "Banka", "Doğrulama kodunuz: 482913", now - 5))
        val row = rows.single()
        assertEquals("482913", row.extractedCode)
        assertEquals("Evdeki Cihaz", row.sourceDevice)
        assertEquals(now - 5, row.timestamp)
        val alert = alerts.single()
        assertTrue(alert.title().contains("482913"))
        assertEquals("Banka", alert.text())
        assertEquals("Evdeki Cihaz", alert.extras.getCharSequence(Notification.EXTRA_SUB_TEXT).toString())
        val copy = shadowOf(alert.actions.single().actionIntent).savedIntent
        assertEquals("482913", copy.getStringExtra("code"))
        assertEquals("bridge_codes", alert.channelId)
        assertFalse(alert.goesOn)
        // Another one's alert stays when this code is destroyed.
        arrives(RemoteEvent.Sms("com.sms", "Kargo", "Paketiniz yolda", now - 4))
        runBlocking { CodeShredder.shredAll(context) }
        assertEquals("Paketiniz yolda", alerts.single().text())
    }

    @Test
    fun `of an app kept by title alone nothing else arrives`() {
        runBlocking {
            AppDatabase.getDatabase(context).appPreferenceDao().insert(AppPreferenceEntity("com.bank", true, titleOnly = true))
        }
        arrives(
            RemoteEvent.Note("com.bank", "Bank", "Hesabınız", "Kodunuz 482913", null, null, now - 9),
            RemoteEvent.Call("com.bank", "Ayşe", State.MISSED, now - 5),
        )
        val (note, call) = rows
        assertEquals("Hesabınız", note.title)
        assertNull(note.content)
        assertNull(note.extractedCode)
        assertTrue(alerts.none { "482913" in it.extras.toString() })
        // That a call was missed is all there is to say about it.
        assertEquals(context.getString(R.string.bridge_call_missed), call.content)
    }

    private val Notification.goesOn get() = flags and Notification.FLAG_INSISTENT != 0

    @Test
    fun `a call rings on for as long as it can still be ringing, but not in quiet hours`() {
        arrives(RemoteEvent.Call("com.phone", "Annem", State.RINGING, now - 40_000))
        val ringing = alerts.single()
        assertEquals("bridge_calls", ringing.channelId)
        assertTrue(ringing.goesOn)
        assertTrue("${ringing.timeoutAfter}", ringing.timeoutAfter in 1..20_000)
        // Missed: said once, and no longer as a phone that rings.
        arrives(RemoteEvent.Call("com.phone", "Annem", State.MISSED, now - 40_000))
        assertEquals("bridge_other", alerts.single().channelId)
        assertFalse(alerts.single().goesOn)
        // The other phone's clock is an hour ahead.
        arrives(RemoteEvent.Call("com.phone", "Can", State.RINGING, now + 3_600_000))
        assertEquals(60_000, alerts.single { it.goesOn }.timeoutAfter)

        context.getSystemService(NotificationManager::class.java).cancelAll()
        prefs.edit().putBoolean("quiet_hours_enabled", true)
            .putInt("quiet_hours_start_hour", 0).putInt("quiet_hours_end_hour", 23).putInt("quiet_hours_end_minute", 59).commit()
        arrives(RemoteEvent.Call("com.phone", "Annem", State.RINGING, now))
        assertFalse(alerts.single().goesOn)
    }

    @Test
    fun `with the vault on an alert says nothing of it`() {
        prefs.edit().putBoolean(NotificationWidgetProvider.PREF_VAULT_ON, true).commit()
        arrives(
            RemoteEvent.Sms("com.sms", "Banka", "Doğrulama kodunuz: 482913", now),
            RemoteEvent.Note("com.chat", "Sohbet", "Ayşe", "Selam", "Ayşe", "msg", now),
            RemoteEvent.Call("com.phone", "Annem", State.MISSED, now),
        )
        assertEquals(3, rows.size)
        assertEquals(3, alerts.size)
        for (alert in alerts) {
            val said = alert.extras.keySet().joinToString { alert.extras.get(it).toString() }
            assertFalse(said, listOf("482913", "Banka", "Ayşe", "Selam", "Sohbet", "Annem").any { it in said })
            assertTrue(alert.actions.isNullOrEmpty())
        }
    }

    @Test
    fun `a call rings, and is missed or answered, in one alert`() {
        arrives(RemoteEvent.Call("com.phone", "Annem", State.RINGING, now))
        assertEquals("Annem", alerts.single().text())
        assertTrue("a call that rings is not kept yet", rows.isEmpty())
        arrives(RemoteEvent.Call("com.phone", "Annem", State.MISSED, now))
        assertEquals("Missed call", alerts.single().title())
        assertEquals(listOf("Annem" to "Missed call"), rows.map { it.title to it.content })
        arrives(RemoteEvent.Call("com.phone", null, State.RINGING, now + 1), RemoteEvent.Call("com.phone", null, State.ANSWERED, now + 1))
        assertEquals("the alert goes when somebody picks up", 1, alerts.size)
        assertTrue(rows.last().isRead)
        assertEquals("Unknown number", rows.last().title)
        // One that rang while there was no connection.
        arrives(RemoteEvent.Call("com.phone", "Can", State.RINGING, now - 600_000))
        assertEquals(1, alerts.size)
    }

    @Test
    fun `an event that comes twice is there once, even when it was deleted`() = runBlocking {
        other.courier.put(RemoteEvent.Sms("com.sms", "Banka", "Merhaba", now))
        other.courier.deliver()
        val event = server.events.single()
        bridge.courier.fetch()
        AppDatabase.getDatabase(context).notificationDao().deleteAll()
        context.getSystemService(NotificationManager::class.java).cancelAll()
        server.events += event
        bridge.courier.fetch()
        assertTrue(rows.isEmpty())
        assertTrue(alerts.isEmpty())
    }

    @Test
    fun `the other phone's battery is an alert and no notification to keep`() {
        arrives(RemoteEvent.LowBattery(14, now))
        assertTrue(alerts.single().title().let { "Evdeki Cihaz" in it && "14" in it })
        assertTrue(rows.isEmpty())
    }

    @Test
    fun `a test sounds as a code does and is not kept`() {
        arrives(RemoteEvent.Test(now))
        assertEquals("bridge_codes", alerts.single().channelId)
        assertTrue(alerts.single().text(), "Evdeki Cihaz" in alerts.single().text())
        assertTrue(rows.isEmpty())
    }

    @Test
    fun `a long silence is told once, and again after the phone was heard`() = runBlocking {
        suspend fun beat(silentFor: Long): Int {
            server.silentFor = silentFor
            bridge.heartbeat()
            return alerts.size
        }
        val hour = 3_600_000L
        assertEquals(0, beat(hour - 60_000))
        assertEquals(1, beat(hour + 60_000))
        assertTrue(alerts.single().title(), "Evdeki Cihaz" in alerts.single().title())
        context.getSystemService(NotificationManager::class.java).cancelAll()
        assertEquals("said already", 0, beat(5 * hour))
        assertEquals(0, beat(1_000))
        assertEquals(1, beat(2 * hour))
        assertEquals("it is back", 0, beat(1_000))

        // Without a connection this phone cannot know.
        server.offline = true
        server.silentFor = 5 * hour
        assertThrows(BridgeServer.Unreachable::class.java) { runBlocking { bridge.heartbeat() } }
        assertEquals(0, alerts.size)
        server.offline = false

        // What it sends is a sign of life too.
        store.heardAt = System.currentTimeMillis() - 60_000
        assertEquals(0, beat(5 * hour))
        store.heardAt = 0
        // An iPhone has nothing to send, and is not missed.
        store.peer = store.peer!!.copy(sends = false, at = Long.MAX_VALUE)
        assertEquals(0, beat(5 * hour))
    }

    @Test
    fun `a pair that ends on the other phone is told, and the service stops`() = runBlocking {
        val service = ComponentName(context, BridgeService::class.java)
        other.pairing.leave()
        assertFalse(bridge.heartbeat().let { bridge.pairing.isPaired })
        assertTrue(alerts.single().text(), "Evdeki Cihaz" in alerts.single().text())
        assertEquals(service, shadowOf(context).nextStoppedService.component)
        assertFalse(store.saidSilent)
        bridge.pairing.state()
        assertEquals("told once", 1, alerts.size)
    }

    @Test
    fun `a phone that lies still checks in all the same, for as long as it is paired`() = runBlocking {
        val alarms = shadowOf(context.getSystemService(AlarmManager::class.java))
        fun checkIns() = server.calls.count { it == "offer check_in" }
        bridge.sync()
        assertEquals(1, alarms.scheduledAlarms.size)
        assertTrue(alarms.scheduledAlarms.single().isAllowWhileIdle)
        val before = checkIns()
        HeartbeatReceiver().onReceive(context, Intent())
        val until = System.currentTimeMillis() + 5_000
        while (checkIns() == before && System.currentTimeMillis() < until) Thread.sleep(20)
        assertEquals(before + 1, checkIns())
        Thread.sleep(200)
        HeartbeatReceiver().onReceive(context, Intent())
        Thread.sleep(300)
        assertEquals("one was only just", before + 1, checkIns())
        bridge.pairing.leave()
        bridge.sync()
        assertTrue(alarms.scheduledAlarms.isEmpty())
    }

    @Test
    fun `a pair whose keys are gone from this phone is told as well`() = runBlocking {
        vault.forget()
        bridge.pairing.state()
        assertEquals(context.getString(R.string.bridge_lost_title), alerts.single().title())
    }

    @Test
    fun `while no key can be read nothing breaks, and the pair goes on after`() = runBlocking {
        vault.isStuck = true
        BootReceiver().onReceive(context, Intent(Intent.ACTION_BOOT_COMPLETED))
        HeartbeatReceiver().onReceive(context, Intent())
        assertEquals("it asks again later", 1, shadowOf(context.getSystemService(AlarmManager::class.java)).scheduledAlarms.size)
        val running = Robolectric.buildService(BridgeService::class.java).create().startCommand(0, 1)
        assertFalse(shadowOf(running.get()).isStoppedBySelf)
        running.destroy()
        Thread.sleep(300)
        vault.isStuck = false
        assertTrue(bridge.heartbeat())
        assertTrue(bridge.pairing.isPaired && other.pairing.state() is Pairing.State.Paired)
        assertTrue(alerts.isEmpty())
    }

    @Test
    fun `its owner can end a pair whose keys can never be read again`() = runBlocking {
        vault.isStuck = true
        assertEquals(Pairing.State.Unpaired, bridge.pairing.leave())
        vault.isStuck = false
        assertFalse(bridge.pairing.isPaired)
    }

    @Test
    fun `ending it here is no news`() = runBlocking {
        bridge.pairing.leave()
        bridge.heartbeat()
        assertTrue(alerts.isEmpty())
    }

    @Test
    fun `what waits is fetched the moment the screen turns on, and every few seconds while it is`() = runBlocking {
        val power = shadowOf(context.getSystemService(PowerManager::class.java))
        power.turnScreenOn(false)
        store.describe { it.copy(sends = false) }
        val running = Robolectric.buildService(BridgeService::class.java).create().startCommand(0, 1)
        shadowOf(Looper.getMainLooper()).idle()
        Thread.sleep(300)
        suspend fun arrivesWithin(ms: Long): Boolean {
            other.courier.put(RemoteEvent.Sms("com.sms", "Banka", "Kod 4821", System.currentTimeMillis()))
            other.courier.deliver()
            val until = System.currentTimeMillis() + ms
            while (System.currentTimeMillis() < until) {
                if (server.events.isEmpty()) return true
                Thread.sleep(20)
            }
            return false
        }
        try {
            assertFalse("the screen is off", arrivesWithin(1_000))
            power.turnScreenOn(true)
            context.sendBroadcast(Intent(Intent.ACTION_SCREEN_ON))
            shadowOf(Looper.getMainLooper()).idle()
            // Far less than the half minute it takes with the screen off, and enough for a busy computer.
            assertTrue(arrivesWithin(10_000))
            assertTrue(arrivesWithin(15_000))
        } finally {
            // It would go on into the next test.
            running.destroy()
        }
    }

    // --- No loop ---

    @Test
    fun `what came from the other phone never goes back`() = runBlocking {
        store.choice = Choice(onlyListed = false)
        arrives(RemoteEvent.Note("com.chat", "Sohbet", "Ayşe", "Selam", "Ayşe", "msg", now))
        // Were it handed to the forwarder all the same.
        assertFalse(bridge.forwarder.captured(rows))
        // The alert for it, as Android tells the listener.
        AppDatabase.getDatabase(context).appPreferenceDao().insert(AppPreferenceEntity(context.packageName, true))
        val listener = Robolectric.buildService(NotificationListener::class.java).create().get()
        @Suppress("DEPRECATION")
        listener.onNotificationPosted(
            StatusBarNotification(context.packageName, context.packageName, 1, null, 1, 0, 0, alerts.single(), UserHandle.getUserHandleForUid(1), now)
        )
        Thread.sleep(300)
        assertEquals(1, rows.size)
        assertEquals(emptyList<RemoteEvent>(), sent())
    }

    // --- What goes ---

    @Test
    fun `the listener hands on what it keeps of the apps that were picked`() = runBlocking {
        store.choice = Choice(apps = setOf("com.chat"))
        val apps = AppDatabase.getDatabase(context).appPreferenceDao()
        for (app in listOf("com.chat", "com.game")) apps.insert(AppPreferenceEntity(app, true))
        val listener = Robolectric.buildService(NotificationListener::class.java).create().get()
        for (app in listOf("com.chat", "com.game")) {
            val posted = Notification.Builder(context, "c").setSmallIcon(android.R.drawable.star_on)
                .setContentTitle("Ayşe").setContentText("Selam").build()
            @Suppress("DEPRECATION")
            listener.capture(StatusBarNotification(app, app, 1, null, 1, 0, 0, posted, UserHandle.getUserHandleForUid(1), System.currentTimeMillis()), live = true)
        }
        // It goes on its own, beside the listener's work.
        val until = System.currentTimeMillis() + 10_000
        while (server.events.isEmpty() && System.currentTimeMillis() < until) Thread.sleep(20)
        val note = sent().single() as RemoteEvent.Note
        assertEquals(listOf("com.chat", "Ayşe", "Selam"), listOf(note.app, note.title, note.text))
    }

    @Test
    fun `of an app kept by title alone nothing else goes to the other phone`() = runBlocking {
        store.choice = Choice(apps = setOf("com.bank"))
        AppDatabase.getDatabase(context).appPreferenceDao().insert(AppPreferenceEntity("com.bank", true, titleOnly = true))
        val listener = Robolectric.buildService(NotificationListener::class.java).create().get()
        val posted = Notification.Builder(context, "c").setSmallIcon(android.R.drawable.star_on)
            .setContentTitle("Hesabınız").setContentText("1.250 TL çekildi").build()
        @Suppress("DEPRECATION")
        listener.capture(StatusBarNotification("com.bank", "com.bank", 1, null, 1, 0, 0, posted, UserHandle.getUserHandleForUid(1), System.currentTimeMillis()), live = true)
        val until = System.currentTimeMillis() + 10_000
        while (server.events.isEmpty() && System.currentTimeMillis() < until) Thread.sleep(20)
        val note = sent().single() as RemoteEvent.Note
        assertEquals("Hesabınız", note.title)
        assertTrue(note.text.isNullOrEmpty())
    }

    @Test
    fun `which apps go is the owner's choice, and a hidden one has to be picked itself`() = runBlocking {
        prefs.edit().putStringSet("hidden_apps", setOf("com.secret")).commit()
        val rows = listOf("com.chat", "com.game", "com.secret").map { row(it, "a", "b") }
        suspend fun going(choice: Choice): List<String> {
            store.choice = choice
            bridge.forwarder.captured(rows)
            return sent().map { (it as RemoteEvent.Note).app }
        }
        assertEquals(emptyList<String>(), going(Choice()))
        assertEquals(listOf("com.chat"), going(Choice(apps = setOf("com.chat"))))
        assertEquals(listOf("com.chat"), going(Choice(onlyListed = false, apps = setOf("com.game"))))
        assertEquals(listOf("com.secret"), going(Choice(apps = setOf("com.secret"))))
        // Neither what the owner wrote, nor what is long past, nor what came before the phones were paired.
        store.choice = Choice(onlyListed = false)
        assertFalse(bridge.forwarder.captured(listOf(row("com.chat", "a", "b").copy(isOwn = true), row("com.chat", "a", "b", store.pair!!.since - 1))))
        store.pair = store.pair!!.copy(since = 1)
        assertFalse(bridge.forwarder.captured(listOf(row("com.chat", "a", "b", now - 25 * 3_600_000L))))
        assertTrue(bridge.forwarder.captured(listOf(row("com.chat", "a", "b", now - 23 * 3_600_000L))))
    }

    @Test
    fun `an SMS goes once, whether it is received or shown first`() = runBlocking {
        shadowOf(context).run { grantPermissions(Manifest.permission.RECEIVE_SMS) }
        org.robolectric.shadows.ShadowTelephony.ShadowSms.setDefaultSmsPackage("com.sms")
        assertTrue(bridge.forwarder.sms("+905321234567", "Kodunuz 482913"))
        assertFalse(bridge.forwarder.captured(listOf(row("com.sms", "Banka", "Kodunuz 482913"))))
        assertTrue(bridge.forwarder.captured(listOf(row("com.sms", "Ayşe", "Selam"))))
        assertFalse(bridge.forwarder.sms("+905321234567", "Selam"))
        assertTrue("said twice, sent twice", bridge.forwarder.sms("+905321234567", "Selam"))
        assertEquals(
            listOf("+905321234567" to "Kodunuz 482913", "Ayşe" to "Selam", "+905321234567" to "Selam"),
            sent().map { (it as RemoteEvent.Sms).from to it.text }
        )
        store.choice = Choice(codesOnly = true)
        assertFalse(bridge.forwarder.sms("Ayşe", "Akşam geliyor musun?"))
        assertTrue(bridge.forwarder.sms("Banka", "Onay kodu: 1234"))
        store.choice = Choice(sms = false)
        assertFalse(bridge.forwarder.sms("Banka", "Onay kodu: 5678"))
    }

    @Test
    fun `calls are followed from the first ring to the end`() {
        val tracker = CallTracker()
        assertEquals(CallTracker.Call(null, 1, State.RINGING), tracker.rings(null, 1))
        assertEquals("the number comes a moment later", CallTracker.Call("1", 1, State.RINGING), tracker.rings("1", 2))
        assertNull(tracker.rings("1", 3))
        assertNull(tracker.rings(null, 3))
        assertEquals(CallTracker.Call("1", 1, State.MISSED), tracker.idle())
        assertNull("told twice", tracker.idle())
        tracker.rings("2", 10)
        assertEquals(CallTracker.Call("2", 10, State.ANSWERED), tracker.answered())
        assertNull(tracker.idle())
        assertNull("a call this phone makes", tracker.answered())
    }

    @Test
    fun `Android's word on the phone's state goes to the other phone`() {
        fun state(state: String, number: String? = null) {
            val intent = Intent(TelephonyManager.ACTION_PHONE_STATE_CHANGED).putExtra(TelephonyManager.EXTRA_STATE, state)
            @Suppress("DEPRECATION")
            if (number != null) intent.putExtra(TelephonyManager.EXTRA_INCOMING_NUMBER, number)
            CallReceiver().onReceive(context, intent)
            Thread.sleep(200)
        }
        shadowOf(context).grantPermissions(Manifest.permission.READ_CALL_LOG)
        state(TelephonyManager.EXTRA_STATE_RINGING)
        state(TelephonyManager.EXTRA_STATE_RINGING, "+905321234567")
        state(TelephonyManager.EXTRA_STATE_IDLE)
        state(TelephonyManager.EXTRA_STATE_IDLE, "")
        assertEquals(
            listOf("+905321234567" to State.RINGING, "+905321234567" to State.MISSED),
            sent().map { (it as RemoteEvent.Call).who to it.state }
        )
    }

    @Test
    fun `a slow connection does not hold up what Android tells next`() {
        val held = CompletableDeferred<Unit>()
        server.held = held
        shadowOf(context).grantPermissions(Manifest.permission.READ_CALL_LOG)
        @Suppress("DEPRECATION")
        val rings = Intent(TelephonyManager.ACTION_PHONE_STATE_CHANGED).setClass(context, CallReceiver::class.java)
            .putExtra(TelephonyManager.EXTRA_STATE, TelephonyManager.EXTRA_STATE_RINGING)
            .putExtra(TelephonyManager.EXTRA_INCOMING_NUMBER, "+905321234567")
        fun isOverWithin(seconds: Int): Boolean {
            var isOver = false
            val last = object : BroadcastReceiver() {
                override fun onReceive(context: Context, intent: Intent) {
                    isOver = true
                }
            }
            context.sendOrderedBroadcast(rings, null, last, null, 0, null, null)
            repeat(seconds * 20) {
                shadowOf(Looper.getMainLooper()).idle()
                if (isOver) return true
                Thread.sleep(50)
            }
            return false
        }
        val service = Robolectric.buildService(BridgeService::class.java).create().startCommand(0, 1)
        assertTrue("the service sends it", isOverWithin(4))
        service.destroy()
        CallReceiver.tracker.idle()
        assertFalse("without the service this is all the time there is", isOverWithin(2))
        CallReceiver.tracker.idle()
        held.complete(Unit)
    }

    // --- How this phone is ---

    @Test
    fun `a battery that runs low is told once, and again after it was charged`() = runBlocking {
        suspend fun at(percent: Int, charging: Boolean = false): List<RemoteEvent> {
            bridge.noteBattery(Bridge.Battery(percent, charging))
            return sent()
        }
        assertEquals(0, at(16).size)
        assertEquals(15, (at(15).single() as RemoteEvent.LowBattery).percent)
        assertEquals(0, at(14).size + at(16).size + at(15).size)
        assertEquals(0, at(14, charging = true).size)
        assertEquals(1, at(13).size)
        assertEquals(13, store.self.battery)
        val sticky = Intent().putExtra(BatteryManager.EXTRA_LEVEL, 30).putExtra(BatteryManager.EXTRA_SCALE, 200).putExtra(BatteryManager.EXTRA_PLUGGED, 1)
        assertEquals(15 to true, Bridge.batteryOf(sticky)!!.let { it.percent to it.charging })
    }

    @Test
    fun `the service runs while it has something to do`() = runBlocking {
        val service = ComponentName(context, BridgeService::class.java)
        bridge.sync()
        assertEquals(service, shadowOf(context).nextStartedService.component)
        val running = Robolectric.buildService(BridgeService::class.java).create().startCommand(0, 1)
        assertEquals(R.drawable.ic_notification, shadowOf(running.get()).lastForegroundNotification.smallIcon.resId)
        assertFalse(shadowOf(running.get()).isStoppedBySelf)
        running.destroy()

        // One that only receives does without, once a push reaches it.
        store.describe { it.copy(sends = false) }
        assertTrue(bridge.needsService)
        store.isWokenByPush = true
        assertFalse(bridge.needsService)
        store.describe { it.copy(sends = true) }
        bridge.pairing.leave()
        bridge.sync()
        assertEquals(service, shadowOf(context).nextStoppedService.component)
        assertFalse(store.isWokenByPush)
        assertTrue(shadowOf(Robolectric.buildService(BridgeService::class.java).create().startCommand(0, 1).get()).isStoppedBySelf)
    }

    @Test
    fun `a heartbeat says how this phone is and does what was left undone`() = runBlocking {
        server.offline = true
        bridge.forwarder.sms("Banka", "Onay kodu: 1234")
        assertFalse(bridge.courier.deliver())
        server.offline = false
        other.courier.put(RemoteEvent.Sms("com.sms", "Ayşe", "Selam", now))
        other.courier.deliver()
        store.describe { it.copy(name = "Yanımdaki") }
        assertTrue(bridge.heartbeat())
        assertEquals("Selam", rows.single().content)
        assertEquals("Onay kodu: 1234", (sent().single() as RemoteEvent.Sms).text)
        assertEquals("Yanımdaki", (other.pairing.state() as Pairing.State.Paired).peer?.name)
    }
}
