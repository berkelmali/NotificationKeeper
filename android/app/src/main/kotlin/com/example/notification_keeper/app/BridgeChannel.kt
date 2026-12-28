package com.example.notification_keeper.app

import android.app.Activity
import android.util.Log
import com.example.notification_keeper.bridge.Bridge
import com.example.notification_keeper.bridge.BridgeServer
import com.example.notification_keeper.bridge.BridgeWorker
import com.example.notification_keeper.bridge.Choice
import com.example.notification_keeper.bridge.KeyVault
import com.example.notification_keeper.bridge.Pairing
import com.example.notification_keeper.bridge.Permission
import com.example.notification_keeper.bridge.PhoneStatus
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Pairing, and how the pair is, for the app's own screens. */
class BridgeChannel(private val activity: Activity, private val scope: CoroutineScope) : MethodChannel.MethodCallHandler {
    /** As far as the screens know; null until one has asked. */
    @Volatile
    private var paired: Boolean? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val bridge = Bridge.of(activity)
        if (call.method == "available") return result.success(bridge != null)
        if (bridge == null) return result.error("UNAVAILABLE", null, null)
        val pairing = bridge.pairing
        when (call.method) {
            // Asked again every few seconds while a pairing is under way: asking moves it on.
            "state" -> answer(bridge, result) { pairing.state() }
            "offer" -> answer(bridge, result) { pairing.offer() }
            "join" -> answer(bridge, result) { pairing.join(call.argument<String>("code").orEmpty()) }
            "confirm" -> answer(bridge, result) { pairing.confirm() }
            "leave" -> answer(bridge, result) { pairing.leave() }
            "describe" -> answer(bridge, result) {
                bridge.store.describe {
                    it.copy(
                        name = call.argument<String>("name").orEmpty().trim().take(PhoneStatus.NAME_LENGTH),
                        sends = call.argument<Boolean>("sends") != false,
                        receives = call.argument<Boolean>("receives") != false,
                    )
                }
                // Whether the service has something to do hangs on it.
                bridge.sync()
                pairing.checkIn()
            }
            // Takes as long as the other phone does, up to a minute.
            "test" -> scope.launch(Dispatchers.IO) {
                val outcome = try {
                    bridge.courier.test()
                } catch (e: Exception) {
                    Log.w(TAG, "Not tested: ${e.message}")
                    null
                }
                withContext(Dispatchers.Main) { if (outcome != null) result.success(outcome.name) else result.error("FAILED", null, null) }
            }
            "choice" -> settings(result) { bridge.store.choice.toMap() }
            "choose" -> settings(result) {
                val before = bridge.store.choice
                bridge.store.choice = Choice(
                    sms = call.argument<Boolean>("sms") ?: before.sms,
                    codesOnly = call.argument<Boolean>("codesOnly") ?: before.codesOnly,
                    calls = call.argument<Boolean>("calls") ?: before.calls,
                    onlyListed = call.argument<Boolean>("onlyListed") ?: before.onlyListed,
                    apps = call.argument<List<String>>("apps")?.toSet() ?: before.apps,
                )
                bridge.store.choice.toMap()
            }
            "permissions" -> result.success(Permission.entries.associate { it.name to it.isGranted(activity) })
            "ask" -> {
                Permission.entries.firstOrNull { it.name == call.argument<String>("permission") }?.ask(activity)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /** Read and written at once, unless the keys cannot be used now. */
    private fun settings(result: MethodChannel.Result, work: () -> Map<String, Any?>) {
        val settings = try {
            work()
        } catch (e: KeyVault.Unreadable) {
            return result.error("OFFLINE", e.message, null)
        }
        result.success(settings)
    }

    private fun answer(bridge: Bridge, result: MethodChannel.Result, step: suspend () -> Pairing.State) {
        scope.launch(Dispatchers.IO) {
            try {
                val state = step()
                val isPaired = state is Pairing.State.Paired
                if (isPaired != paired) {
                    paired = isPaired
                    bridge.sync()
                    // Tells the other phone at once how this one is, and where a push reaches it.
                    if (isPaired) BridgeWorker.soon(activity.applicationContext)
                }
                withContext(Dispatchers.Main) { result.success(mapOf("self" to bridge.store.self.toMap()) + state.toMap()) }
            } catch (e: Exception) {
                Log.w(TAG, "Not done: ${e.message}")
                val code = if (e is BridgeServer.Unreachable) "OFFLINE" else "FAILED"
                withContext(Dispatchers.Main) { result.error(code, e.message, null) }
            }
        }
    }

    private fun Pairing.State.toMap(): Map<String, Any?> = when (this) {
        is Pairing.State.Unpaired -> mapOf("state" to "unpaired")
        is Pairing.State.Waiting -> mapOf("state" to "waiting", "code" to code, "until" to until)
        is Pairing.State.Connecting -> mapOf("state" to "connecting")
        is Pairing.State.Comparing -> mapOf("state" to "comparing", "number" to number)
        is Pairing.State.Confirmed -> mapOf("state" to "confirmed", "number" to number)
        is Pairing.State.Paired -> mapOf("state" to "paired", "self" to self.toMap(), "peer" to peer?.toMap(), "seen" to seen)
        is Pairing.State.Failed -> mapOf("state" to "failed", "why" to why.name)
    }

    private fun Choice.toMap() = mapOf(
        "sms" to sms, "codesOnly" to codesOnly, "calls" to calls, "onlyListed" to onlyListed, "apps" to apps.toList(),
    )

    private fun PhoneStatus.toMap() = mapOf(
        "name" to name, "sends" to sends, "receives" to receives, "battery" to battery, "charging" to charging, "at" to at,
    )

    companion object {
        const val NAME = "com.example.notification_keeper/bridge"
        private const val TAG = "BridgeChannel"
    }
}
