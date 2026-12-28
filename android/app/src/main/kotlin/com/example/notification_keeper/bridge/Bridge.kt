package com.example.notification_keeper.bridge

import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.SystemClock
import android.util.Log
import com.example.notification_keeper.app.BuildConfig
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.service.AlertChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

/** The Device Bridge of this phone: one for the whole app, or none in a build without a server. */
class Bridge(private val context: Context, server: BridgeServer, val store: BridgeStore, vault: KeyVault) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val database get() = AppDatabase.getDatabase(context)

    private val arrival = Arrival(context, store)
    val pairing = Pairing(
        server, store, vault, onEnd = { database.bridgeDao().clearOutbox() },
        onLost = { peer ->
            arrival.lost(peer)
            // Nothing is left to do in the background, and its notification would say otherwise.
            sync()
        }
    )
    val courier = Courier(server, store, vault, pairing, { database.bridgeDao() }, arrived = arrival::take)
    val forwarder = Forwarder(context, store, courier)

    /** Outlives the receiver or the screen that asked for it. */
    fun launch(work: suspend () -> Unit): Job = scope.launch {
        try {
            work()
        } catch (e: BridgeServer.Unreachable) {
            BridgeWorker.soon(context)
        } catch (e: Exception) {
            Log.w(TAG, "Not done: ${e.message}")
        }
    }

    /** The listener has kept [rows]: what the owner chose of them goes to the other phone. */
    fun captured(rows: List<NotificationEntity>) {
        launch { if (forwarder.captured(rows)) deliver() }
    }

    /** Sends what waits, now or as soon as it can be. */
    suspend fun deliver() {
        if (!courier.deliver()) BridgeWorker.soon(context)
    }

    /** Whether the service has something to do here: see [BridgeService]. While that cannot be read, it goes on. */
    val needsService: Boolean
        get() = try {
            courier.isSending || pairing.isPaired && store.self.receives && !store.isWokenByPush
        } catch (e: KeyVault.Unreadable) {
            true
        }

    /** Whether there is no pair, nor one still to be left. One that cannot be read now is one. */
    val isIdle: Boolean
        get() = try {
            !pairing.isPaired && !store.leaving
        } catch (e: KeyVault.Unreadable) {
            false
        }

    /**
     * Everything that is due now and then: tells the other phone how this one is,
     * sends what waits, brings what is there. False when it is to be tried again.
     */
    suspend fun heartbeat(): Boolean {
        if (isIdle) {
            sync()
            return true
        }
        noteBattery(battery())
        val token = if (pairing.isPaired && store.self.receives) Push.token(context) else null
        store.isWokenByPush = token != null
        noteSilence(pairing.checkIn(token))
        lastBeat = SystemClock.elapsedRealtime()
        // The pair may have ended on the other phone, or it no longer wants anything.
        sync()
        val delivered = courier.deliver()
        courier.fetch()
        database.bridgeDao().forgetSeenBefore(System.currentTimeMillis() - SEEN_MS)
        return delivered
    }

    /** Starts or stops what works in the background, as the pair and the owner's choices ask for. */
    fun sync() {
        val paired = pairing.isPaired
        if (paired || store.leaving) {
            BridgeWorker.schedule(context)
            HeartbeatReceiver.arm(context)
        } else {
            BridgeWorker.cancel(context)
            HeartbeatReceiver.disarm(context)
        }
        if (!paired && store.isWokenByPush) {
            store.isWokenByPush = false
            Push.forget(context)
        }
        if (paired && store.self.receives) {
            for (channel in listOf(AlertChannel.BRIDGE_CODES, AlertChannel.BRIDGE_CALLS, AlertChannel.BRIDGE)) channel.prepare(context)
        }
        BridgeService.set(context, needsService)
    }

    class Battery(val percent: Int, val charging: Boolean)

    private fun battery(): Battery? =
        context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))?.let(::batteryOf)

    /** Notes how the battery is, and tells the other phone, once, that it runs low. */
    suspend fun noteBattery(battery: Battery?) {
        if (battery == null) return
        val self = store.self
        if (self.battery != battery.percent || self.charging != battery.charging) {
            store.describe { it.copy(battery = battery.percent, charging = battery.charging) }
        }
        when {
            battery.charging || battery.percent >= BATTERY_FINE -> if (store.saidBatteryLow) store.saidBatteryLow = false
            battery.percent <= BATTERY_LOW && !store.saidBatteryLow -> {
                if (courier.put(RemoteEvent.LowBattery(battery.percent, System.currentTimeMillis()))) store.saidBatteryLow = true
            }
        }
    }

    /** When this phone last checked in, by the time it has been on. */
    @Volatile
    var lastBeat: Long? = null
        private set

    /** Tells the owner, once, that nothing is heard of a phone that sends. */
    internal fun noteSilence(state: Pairing.State, now: Long = System.currentTimeMillis()) {
        if (state !is Pairing.State.Paired) return
        val heard = maxOf(state.seen ?: return, store.heardAt)
        val isSilent = store.self.receives && state.peer?.sends != false && now - heard > SILENCE_MS
        if (isSilent == store.saidSilent) return
        store.saidSilent = isSilent
        if (isSilent) arrival.silent() else arrival.heardAgain()
    }

    companion object {
        private const val TAG = "Bridge"

        /** As in lib/domain/models/bridge_state.dart. A phone checks in two or three times in it. */
        private const val SILENCE_MS = 60 * 60_000L
        private const val BATTERY_LOW = 15

        /** It has to get here first, or one going up and down by a percent would be told again and again. */
        private const val BATTERY_FINE = 25

        /** Longer than an event stays on the server. */
        private const val SEEN_MS = 3 * 24 * 60 * 60_000L

        /** Only https: a session must not go over the air for anybody to read. */
        private val isAvailable: Boolean
            get() = BuildConfig.BRIDGE_KEY.isNotEmpty() &&
                (BuildConfig.BRIDGE_URL.startsWith("https://") || BuildConfig.DEBUG && BuildConfig.BRIDGE_URL.isNotEmpty())

        @Volatile
        private var instance: Bridge? = null

        fun of(context: Context): Bridge? {
            instance?.let { return it }
            if (!isAvailable) return null
            return synchronized(this) {
                instance ?: create(context.applicationContext).also { instance = it }
            }
        }

        private fun create(context: Context): Bridge {
            val store = BridgeStore(context, KeystoreVault)
            return Bridge(context, SupabaseServer(BuildConfig.BRIDGE_URL, BuildConfig.BRIDGE_KEY, store), store, KeystoreVault)
        }

        /** For tests, whose builds have no server. */
        internal fun use(bridge: Bridge?) {
            instance = bridge
        }

        fun batteryOf(intent: Intent): Battery? {
            val level = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
            val scale = intent.getIntExtra(BatteryManager.EXTRA_SCALE, -1)
            if (level < 0 || scale <= 0) return null
            return Battery(level * 100 / scale, intent.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) != 0)
        }
    }
}
