package com.example.notification_keeper.bridge

import android.Manifest
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.SystemClock
import android.provider.Telephony
import android.telephony.TelephonyManager
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.withTimeoutOrNull

/**
 * Lets [work] finish although [BroadcastReceiver.onReceive] is over, and sends what came of it.
 *
 * Android tells an app one thing after the other. While the service runs, the
 * broadcast ends once the event is stored: a call that rings must not wait for an
 * SMS that is sent over a slow connection. Without the service nothing else keeps
 * the app going, so it takes the time that Android allows.
 */
private fun BroadcastReceiver.afterwards(bridge: Bridge, work: suspend () -> Boolean) {
    val pending = goAsync()
    val stored = CompletableDeferred<Unit>()
    // What is left at the end waits in the outbox, and goes with the retry.
    val job = bridge.launch {
        val isNew = try {
            work()
        } finally {
            stored.complete(Unit)
        }
        if (isNew) bridge.deliver()
    }
    bridge.launch {
        try {
            withTimeoutOrNull(BROADCAST_MS) { if (BridgeService.isRunning) stored.await() else job.join() }
        } finally {
            // There is none when Android is not the one that called.
            pending?.finish()
        }
    }
}

private const val BROADCAST_MS = 8_000L

/** An SMS has come. Android sends this to every app that may read SMS, code and all. */
class SmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
        val bridge = Bridge.of(context) ?: return
        // A long SMS comes in parts.
        val parts = Telephony.Sms.Intents.getMessagesFromIntent(intent)?.filterNotNull().orEmpty()
        val number = parts.firstOrNull()?.displayOriginatingAddress ?: return
        val text = parts.joinToString("") { it.displayMessageBody.orEmpty() }
        if (text.isNotBlank()) afterwards(bridge) { bridge.forwarder.sms(number, text) }
    }
}

/** The phone rings, is picked up, or is quiet again. */
class CallReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != TelephonyManager.ACTION_PHONE_STATE_CHANGED) return
        val bridge = Bridge.of(context) ?: return
        @Suppress("DEPRECATION") // There is no other way to the number short of being the phone app.
        val key = TelephonyManager.EXTRA_INCOMING_NUMBER
        val call = when (intent.getStringExtra(TelephonyManager.EXTRA_STATE)) {
            TelephonyManager.EXTRA_STATE_RINGING -> {
                // Told twice to an app that may know the number, first without it.
                val mayKnow = context.checkSelfPermission(Manifest.permission.READ_CALL_LOG) == PackageManager.PERMISSION_GRANTED
                if (mayKnow && !intent.hasExtra(key)) return
                tracker.rings(intent.getStringExtra(key)?.ifBlank { null }, System.currentTimeMillis())
            }
            TelephonyManager.EXTRA_STATE_OFFHOOK -> tracker.answered()
            TelephonyManager.EXTRA_STATE_IDLE -> tracker.idle()
            else -> null
        } ?: return
        afterwards(bridge) { bridge.forwarder.call(call) }
    }

    internal companion object {
        val tracker = CallTracker()
    }
}

/**
 * The heartbeat of a phone that lies still, unplugged: there Android puts off the
 * [BridgeWorker] for hours, and the other phone would take that for silence.
 */
class HeartbeatReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val bridge = Bridge.of(context) ?: return
        if (bridge.isIdle) return
        // First: without a connection the heartbeat does not come that far.
        arm(context)
        val last = bridge.lastBeat
        if (last != null && SystemClock.elapsedRealtime() - last < FRESH_MS) return
        val pending = goAsync()
        val beat = bridge.launch { bridge.heartbeat() }
        bridge.launch {
            try {
                withTimeoutOrNull(BROADCAST_MS) { beat.join() }
            } finally {
                pending?.finish()
            }
        }
    }

    companion object {
        /** Android may make it three quarters longer. */
        private const val EVERY_MS = 20 * 60_000L
        private const val FRESH_MS = 10 * 60_000L

        private fun intent(context: Context) = PendingIntent.getBroadcast(
            context, 0, Intent(context, HeartbeatReceiver::class.java), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        fun arm(context: Context) {
            context.getSystemService(AlarmManager::class.java)
                ?.setAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, SystemClock.elapsedRealtime() + EVERY_MS, intent(context))
        }

        fun disarm(context: Context) {
            context.getSystemService(AlarmManager::class.java)?.cancel(intent(context))
        }
    }
}

/** The phone was switched on, or the app updated: the service does not come back by itself. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED && intent.action != Intent.ACTION_MY_PACKAGE_REPLACED) return
        val bridge = Bridge.of(context) ?: return
        // Just after the phone was switched on the keys may not be there yet: then the worker sees to it.
        afterwards(bridge) {
            bridge.sync()
            false
        }
    }
}
