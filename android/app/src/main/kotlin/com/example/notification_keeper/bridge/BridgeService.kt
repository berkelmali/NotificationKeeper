package com.example.notification_keeper.bridge

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.net.ConnectivityManager
import android.net.Network
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import com.example.notification_keeper.app.R
import com.example.notification_keeper.service.OpenRequest
import com.example.notification_keeper.service.setLogo
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull

/**
 * Keeps the app alive on the phone that lies at home: some phones stop an app
 * nobody opens, and with it the listener. It sends what waits the moment there is
 * a connection again, and watches the battery.
 *
 * The phone that only receives does without: a push wakes it. Where none can (see
 * [Push]), this asks the server: every few seconds while the screen is on, for
 * whoever waits for a code looks at it, and twice a minute while it is off.
 */
class BridgeService : Service() {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private var begun = false

    private val network = object : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) {
            val bridge = Bridge.of(this@BridgeService) ?: return
            bridge.launch {
                bridge.deliver()
                bridge.courier.fetch()
            }
        }
    }

    private val battery = object : BroadcastReceiver() {
        private var last: Bridge.Battery? = null

        override fun onReceive(context: Context, intent: Intent) {
            // Comes every few seconds, with the voltage and the temperature.
            val now = Bridge.batteryOf(intent) ?: return
            if (now.percent == last?.percent && now.charging == last?.charging) return
            last = now
            val bridge = Bridge.of(context) ?: return
            bridge.launch {
                bridge.noteBattery(now)
                bridge.deliver()
            }
        }
    }

    private val now = Channel<Unit>(Channel.CONFLATED)

    /** While the phone slept, the waiting below did too. */
    private val screen = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            now.trySend(Unit)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val bridge = Bridge.of(this)
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_REMOTE_MESSAGING
        } else 0
        try {
            ServiceCompat.startForeground(this, NOTIFICATION_ID, notification(bridge), type)
        } catch (e: IllegalStateException) {
            // Android restarted it at a moment when it may not be. The heartbeat goes on without.
            Log.w(TAG, "Not in the foreground: ${e.message}")
            stopSelf()
            return START_NOT_STICKY
        }
        if (bridge == null || !bridge.needsService) {
            stopSelf()
            return START_NOT_STICKY
        }
        begin(bridge)
        return START_STICKY
    }

    private fun begin(bridge: Bridge) {
        if (begun) return
        begun = true
        isRunning = true
        getSystemService(ConnectivityManager::class.java).registerDefaultNetworkCallback(network)
        ContextCompat.registerReceiver(
            this, battery, IntentFilter(Intent.ACTION_BATTERY_CHANGED), ContextCompat.RECEIVER_NOT_EXPORTED
        )
        ContextCompat.registerReceiver(this, screen, IntentFilter(Intent.ACTION_SCREEN_ON), ContextCompat.RECEIVER_NOT_EXPORTED)
        val power = getSystemService(PowerManager::class.java)
        scope.launch {
            var looked = SystemClock.elapsedRealtime()
            while (true) {
                val atOnce = withTimeoutOrNull(if (power.isInteractive) SCREEN_MS else ASK_MS) { now.receive() } != null
                try {
                    if (atOnce || !bridge.store.isWokenByPush) bridge.courier.fetch()
                    if (atOnce || SystemClock.elapsedRealtime() - looked >= PAIR_MS) {
                        looked = SystemClock.elapsedRealtime()
                        // Nothing waiting looks the same as no pair any more.
                        bridge.noteSilence(bridge.pairing.state())
                    }
                } catch (e: CancellationException) {
                    throw e
                } catch (e: Exception) {
                    // No connection: the next time, or when there is one again.
                }
            }
        }
    }

    override fun onDestroy() {
        scope.cancel()
        if (begun) {
            isRunning = false
            getSystemService(ConnectivityManager::class.java).unregisterNetworkCallback(network)
            unregisterReceiver(battery)
            unregisterReceiver(screen)
        }
        super.onDestroy()
    }

    private fun notification(bridge: Bridge?): Notification {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // There because Android asks for it; it need not catch the eye.
            getSystemService(NotificationManager::class.java)?.createNotificationChannel(
                NotificationChannel(CHANNEL, getString(R.string.bridge_service_channel), NotificationManager.IMPORTANCE_LOW)
                    .apply { setShowBadge(false) }
            )
        }
        val sends = try {
            bridge?.courier?.isSending == true
        } catch (e: KeyVault.Unreadable) {
            false
        }
        return NotificationCompat.Builder(this, CHANNEL)
            .setLogo(this)
            .setContentTitle(getString(R.string.bridge_service_title))
            .setContentText(getString(if (sends) R.string.bridge_service_sends else R.string.bridge_service_receives))
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(OpenRequest.pendingIntent(this, NOTIFICATION_ID, null))
            .build()
    }

    companion object {
        private const val TAG = "BridgeService"
        private const val CHANNEL = "bridge_service"
        private const val NOTIFICATION_ID = 0x4e4b
        private const val ASK_MS = 30_000L
        private const val SCREEN_MS = 5_000L
        private const val PAIR_MS = 60_000L

        /** Whether it keeps the app going right now. */
        @Volatile
        var isRunning = false
            private set

        fun set(context: Context, needed: Boolean) {
            val intent = Intent(context, BridgeService::class.java)
            try {
                if (needed) ContextCompat.startForegroundService(context, intent) else context.stopService(intent)
            } catch (e: IllegalStateException) {
                // From the background Android allows it only now and then, for one with
                // the battery exemption always. It is started again when the app opens.
                Log.w(TAG, "Not started: ${e.message}")
            }
        }
    }
}
