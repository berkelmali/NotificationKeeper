package com.example.notification_keeper.bridge

import android.content.Context
import org.json.JSONObject

/**
 * What the bridge has to remember, sealed with a key from the Keystore: a session
 * is as good as a password. On another phone, where that key does not exist, all
 * of it reads as not there, and that phone is simply not paired.
 */
class BridgeStore(context: Context, private val vault: KeyVault) {
    private val prefs = context.applicationContext.getSharedPreferences(FILE, Context.MODE_PRIVATE)

    /** The pair this phone belongs to. [name] is what the owner calls this phone. */
    data class Pair(val id: String, val side: Handshake.Side)

    /** This phone's anonymous user on the server. */
    data class Session(val access: String, val refresh: String, val expiresAt: Long)

    var pair: Pair?
        get() = read("pair")?.let { Pair(it.getString("id"), Handshake.Side.valueOf(it.getString("side"))) }
        set(value) = write("pair", value?.let { JSONObject().put("id", it.id).put("side", it.side.name) })

    var session: Session?
        get() = read("session")?.let { Session(it.getString("access"), it.getString("refresh"), it.getLong("expiresAt")) }
        set(value) = write(
            "session",
            value?.let { JSONObject().put("access", it.access).put("refresh", it.refresh).put("expiresAt", it.expiresAt) }
        )

    /** What this phone tells the other one about itself. */
    var self: PhoneStatus
        get() = read("self")?.let(PhoneStatus::of) ?: PhoneStatus()
        set(value) = write("self", value.toJson())

    /** What the other phone last told. */
    var peer: PhoneStatus?
        get() = read("peer")?.let(PhoneStatus::of)
        set(value) = write("peer", value?.toJson())

    /** The server has not heard yet that this phone left its pair. */
    var leaving: Boolean
        get() = prefs.getBoolean("leaving", false)
        set(value) = prefs.edit().putBoolean("leaving", value).apply()

    fun forgetPair() {
        pair = null
        peer = null
        vault.forget()
    }

    private fun read(name: String): JSONObject? {
        val sealed = prefs.getString(name, null) ?: return null
        return try {
            Envelope.open(vault.ownKey, FILE, name, sealed)?.let(::JSONObject)
        } catch (e: Exception) {
            null
        }
    }

    // Written before going on: a session that was renewed cannot be renewed with the old one again.
    private fun write(name: String, value: JSONObject?) {
        val edit = prefs.edit()
        if (value == null) edit.remove(name) else edit.putString(name, Envelope.seal(vault.ownKey, FILE, name, value.toString()))
        edit.commit()
    }

    private companion object {
        const val FILE = "notification_keeper_bridge"
    }
}
