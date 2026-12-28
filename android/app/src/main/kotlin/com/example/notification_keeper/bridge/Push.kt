package com.example.notification_keeper.bridge

import android.content.Context
import android.util.Log
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withTimeoutOrNull
import kotlin.coroutines.resume

/**
 * Being woken through Google's push service, in a build that has a Firebase
 * project (see supabase/README.md) and on a phone that has Google's services.
 * Without, the [BridgeService] asks the server every so often instead.
 *
 * Nothing is asked of Google before two phones are paired.
 */
object Push {
    private const val TAG = "Push"
    private const val PATIENCE_MS = 15_000L

    private fun isSetUp(context: Context) = FirebaseApp.getApps(context).isNotEmpty()

    /** Where this phone is reached, or null when it is not. */
    suspend fun token(context: Context): String? {
        if (!isSetUp(context)) return null
        return withTimeoutOrNull(PATIENCE_MS) {
            suspendCancellableCoroutine { waiting ->
                FirebaseMessaging.getInstance().token.addOnCompleteListener { task ->
                    if (!task.isSuccessful) Log.w(TAG, "No push token: ${task.exception?.message}")
                    if (waiting.isActive) waiting.resume(if (task.isSuccessful) task.result else null)
                }
            }
        }
    }

    fun forget(context: Context) {
        if (isSetUp(context)) FirebaseMessaging.getInstance().deleteToken()
    }
}

/** "Something is waiting for you" (see supabase/functions/wake): that is all a push says. */
class PushService : FirebaseMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        val bridge = Bridge.of(this) ?: return
        // On a thread of its own, which Android waits for.
        runBlocking { bridge.launch { bridge.courier.fetch() }.join() }
    }

    override fun onNewToken(token: String) {
        val bridge = Bridge.of(this) ?: return
        runBlocking { bridge.launch { if (bridge.pairing.isPaired) bridge.heartbeat() }.join() }
    }
}
