package com.example.notification_keeper.app

import android.content.Context
import android.util.Log
import com.example.notification_keeper.bridge.Bridge
import com.example.notification_keeper.bridge.BridgeServer
import com.example.notification_keeper.bridge.Pairing
import com.example.notification_keeper.bridge.PhoneStatus
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Pairing, and how the pair is, for the app's own screens. */
class BridgeChannel(private val context: Context, private val scope: CoroutineScope) : MethodChannel.MethodCallHandler {
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val bridge = Bridge.of(context)
        if (call.method == "available") return result.success(bridge != null)
        if (bridge == null) return result.error("UNAVAILABLE", null, null)
        val pairing = bridge.pairing
        when (call.method) {
            // Asked again every few seconds while a pairing is under way: asking moves it on.
            "state" -> answer(result) { pairing.state() }
            "offer" -> answer(result) { pairing.offer() }
            "join" -> answer(result) { pairing.join(call.argument<String>("code").orEmpty()) }
            "confirm" -> answer(result) { pairing.confirm() }
            "leave" -> answer(result) { pairing.leave() }
            "describe" -> answer(result) {
                bridge.store.self = bridge.store.self.copy(
                    name = call.argument<String>("name").orEmpty().trim().take(PhoneStatus.NAME_LENGTH),
                    sends = call.argument<Boolean>("sends") != false,
                    receives = call.argument<Boolean>("receives") != false,
                )
                pairing.checkIn()
            }
            else -> result.notImplemented()
        }
    }

    private fun answer(result: MethodChannel.Result, step: suspend () -> Pairing.State) {
        scope.launch(Dispatchers.IO) {
            try {
                val state = step().toMap()
                withContext(Dispatchers.Main) { result.success(state) }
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

    private fun PhoneStatus.toMap() = mapOf(
        "name" to name, "sends" to sends, "receives" to receives, "battery" to battery, "charging" to charging, "at" to at,
    )

    companion object {
        const val NAME = "com.example.notification_keeper/bridge"
        private const val TAG = "BridgeChannel"
    }
}
