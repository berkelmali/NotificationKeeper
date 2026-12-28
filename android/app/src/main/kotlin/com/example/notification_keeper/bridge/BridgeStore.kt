package com.example.notification_keeper.bridge

import android.content.Context
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import kotlin.reflect.KProperty

/**
 * What the bridge has to remember, sealed with a key from the Keystore: a session
 * is as good as a password. On another phone, where that key does not exist, all
 * of it reads as not there, and that phone is simply not paired. While the key
 * cannot be read, reading and writing throw [KeyVault.Unreadable].
 */
class BridgeStore(context: Context, private val vault: KeyVault) {
    private val prefs = context.applicationContext.getSharedPreferences(FILE, Context.MODE_PRIVATE)

    /** The pair this phone belongs to, and since when. */
    data class Pair(val id: String, val side: Handshake.Side, val since: Long = 0)

    /** Whether a pair is written down, readable or not. */
    val hasPair get() = prefs.contains("pair")

    /** This phone's anonymous user on the server. */
    data class Session(val access: String, val refresh: String, val expiresAt: Long)

    var pair: Pair?
        get() = read("pair")?.let { Pair(it.getString("id"), Handshake.Side.valueOf(it.getString("side")), it.optLong("since")) }
        set(value) = write("pair", value?.let { JSONObject().put("id", it.id).put("side", it.side.name).put("since", it.since) })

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

    /** Changes what is told, one at a time: the battery and the owner must not undo each other. */
    @Synchronized
    fun describe(change: (PhoneStatus) -> PhoneStatus): PhoneStatus = change(self).also { self = it }

    /** What of this phone goes to the other one. */
    var choice: Choice
        get() = read("choice")?.let {
            val apps = it.getJSONArray("apps")
            Choice(
                it.getBoolean("sms"), it.getBoolean("codesOnly"), it.getBoolean("calls"), it.getBoolean("onlyListed"),
                List(apps.length(), apps::getString).toSet(),
            )
        } ?: Choice()
        set(value) = write(
            "choice",
            JSONObject().put("sms", value.sms).put("codesOnly", value.codesOnly).put("calls", value.calls)
                .put("onlyListed", value.onlyListed).put("apps", JSONArray(value.apps.sorted()))
        )

    /** What the other phone last told. */
    var peer: PhoneStatus?
        get() = read("peer")?.let(PhoneStatus::of)
        set(value) = write("peer", value?.toJson())

    /** The server has not heard yet that this phone left its pair. */
    var leaving by Flag("leaving")

    /** Something was sent, and the other phone not woken for it yet. */
    var owesWaking by Flag("owesWaking")

    /** The server knows where a push reaches this phone. */
    var isWokenByPush by Flag("isWokenByPush")

    /** The other phone knows that this one's battery runs low. */
    var saidBatteryLow by Flag("saidBatteryLow")

    /** The owner knows that nothing is heard of the other phone. */
    var saidSilent by Flag("saidSilent")

    /** When the newest of what came from the other phone happened there. */
    var heardAt: Long
        get() = prefs.getLong("heardAt", 0)
        set(value) = prefs.edit().putLong("heardAt", value).apply()

    private inner class Flag(private val name: String) {
        operator fun getValue(store: BridgeStore, property: KProperty<*>): Boolean = prefs.getBoolean(name, false)
        operator fun setValue(store: BridgeStore, property: KProperty<*>, value: Boolean) =
            prefs.edit().putBoolean(name, value).apply()
    }

    fun forgetPair() {
        pair = null
        peer = null
        owesWaking = false
        saidBatteryLow = false
        saidSilent = false
        heardAt = 0
        vault.forget()
    }

    private fun read(name: String): JSONObject? {
        val sealed = prefs.getString(name, null) ?: return null
        val text = Envelope.open(vault.ownKey, FILE, name, sealed) ?: return null
        return try {
            JSONObject(text)
        } catch (e: JSONException) {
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
