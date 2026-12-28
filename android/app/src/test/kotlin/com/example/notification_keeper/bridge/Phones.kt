package com.example.notification_keeper.bridge

import android.content.Context
import android.content.ContextWrapper
import androidx.room.Room
import com.example.notification_keeper.data.database.AppDatabase
import org.junit.Assert.assertEquals
import org.robolectric.RuntimeEnvironment
import kotlinx.coroutines.CompletableDeferred
import org.json.JSONArray
import org.json.JSONObject
import java.security.SecureRandom
import javax.crypto.SecretKey
import javax.crypto.spec.SecretKeySpec

/** Keys in memory: there is no Android Keystore on a computer. */
class MemoryVault : KeyVault {
    /** Set, no key can be read for now. */
    var isStuck = false

    override var sendKey: SecretKey? = null
        get() = field.also { answer() }
    override var receiveKey: SecretKey? = null
        get() = field.also { answer() }
    override var ownKey: SecretKey = key(ByteArray(32).also { SecureRandom().nextBytes(it) })
        get() = field.also { answer() }

    private fun answer() {
        if (isStuck) throw KeyVault.Unreadable()
    }

    override fun keep(sendKey: ByteArray, receiveKey: ByteArray) {
        this.sendKey = key(sendKey)
        this.receiveKey = key(receiveKey)
    }

    override fun forget() {
        sendKey = null
        receiveKey = null
    }

    companion object {
        fun key(bytes: ByteArray): SecretKey = SecretKeySpec(bytes, "AES")
    }
}

/** A phone of its own, with its own settings, on the computer the tests run on. */
class Phone(private val called: String, server: (BridgeStore) -> BridgeServer) {
    val context: Context = object : ContextWrapper(RuntimeEnvironment.getApplication()) {
        override fun getApplicationContext(): Context = this
        override fun getSharedPreferences(name: String, mode: Int) = super.getSharedPreferences("$called.$name", mode)
    }
    val vault = MemoryVault()
    val store = BridgeStore(context, vault)
    val server = server(store)
    var now = System.currentTimeMillis()
    var pairing = Pairing(this.server, store, vault) { now }

    /** What reached this phone. */
    val inbox = mutableListOf<RemoteEvent>()
    val dao by lazy { Room.inMemoryDatabaseBuilder(context, AppDatabase::class.java).build().bridgeDao() }
    val courier by lazy { Courier(this.server, store, vault, pairing, { dao }, { now }) { _, event -> inbox += event } }

    /** The app is closed and opened again: only what was written down is left. */
    fun restart() {
        pairing = Pairing(server, store, vault) { now }
    }
}

/**
 * One pair on a server, as supabase/migrations has it. (BridgeLiveTest runs
 * against the real thing.) [meddle] can change what a phone is told.
 */
class MemoryServer {
    var pair: JSONObject? = null
    val confirmed = mutableSetOf<String>()
    val status = mutableMapOf<String, String>()
    var expired = false

    /** How long ago the other phone last checked in. */
    var silentFor = 3_000L
    var offline = false
    var meddle: (side: String, answer: JSONObject) -> Unit = { _, _ -> }
    val calls = mutableListOf<String>()
    val woken = mutableListOf<String>()

    /** What is on its way: from which side, its id and its body. */
    val events = mutableListOf<Triple<String, String, String>>()

    /** Does what is asked, and loses the answer. */
    var deaf = false

    /** Set, a send waits for it. */
    var held: CompletableDeferred<Unit>? = null

    fun phone(side: String) = object : BridgeServer {
        override suspend fun call(function: String, arguments: JSONObject): JSONObject {
            if (offline) throw BridgeServer.Unreachable("offline")
            calls += "$side $function"
            if (function == "send_event") held?.await()
            val answer = event(side, function, arguments) ?: answer(side, function, arguments).also { meddle(side, it) }
            if (deaf) throw BridgeServer.Unreachable("no answer")
            return answer
        }

        override suspend fun isWaiting(id: String): Boolean {
            if (offline) throw BridgeServer.Unreachable("offline")
            return events.any { it.second == id }
        }

        override suspend fun wake() {
            if (offline) throw BridgeServer.Unreachable("offline")
            woken += if (side == "offer") "join" else "offer"
        }
    }

    private fun event(side: String, function: String, arguments: JSONObject): JSONObject? = when (function) {
        "send_event" -> {
            val id = arguments.getString("id")
            if (confirmed.size < 2) JSONObject().put("status", "none")
            else {
                if (arguments.getString("body").length > 16_384) throw BridgeServer.Rejected(400, "too long")
                if (events.none { it.second == id }) events += Triple(side, id, arguments.getString("body"))
                JSONObject().put("status", "sent")
            }
        }
        "waiting_events" -> JSONObject().put("events", JSONArray(events.filter { it.first != side }.take(100).map {
            JSONObject().put("id", it.second).put("body", it.third)
        }))
        "received_events" -> {
            val ids = arguments.getJSONArray("ids")
            JSONObject().put("removed", events.count { e -> (0 until ids.length()).any { ids.getString(it) == e.second } }).also {
                events.removeAll { e -> e.first != side && (0 until ids.length()).any { ids.getString(it) == e.second } }
            }
        }
        else -> null
    }

    private fun answer(side: String, function: String, arguments: JSONObject): JSONObject {
        val p = pair
        when (function) {
            "start_pairing" -> {
                pair = JSONObject().put("pair_id", "p").put("commitment", arguments.getString("commitment"))
                return JSONObject().put("status", "waiting").put("pair_id", "p").put("code", "012345").put("expires_at", 99L)
            }
            "join_pairing" -> {
                if (p == null || p.has("join_key") || arguments.getString("code") != "012345") return JSONObject().put("status", "wrong_code")
                p.put("join_key", arguments.getString("public_key")).put("join_nonce", arguments.getString("nonce"))
                return JSONObject().put("status", "joined").put("pair_id", "p").put("commitment", p.getString("commitment"))
            }
            "reveal_pairing" -> p?.put("offer_key", arguments.getString("public_key"))?.put("offer_nonce", arguments.getString("nonce"))
            "confirm_pairing" -> confirmed += side
            "check_in" -> status[side] = arguments.getString("status")
            "leave_pair" -> {
                pair = null
                confirmed.clear()
            }
        }
        val now = pair ?: return JSONObject().put("status", "none")
        return JSONObject(now.toString()).put("confirmed", side in confirmed).put("now", 5_000).put("peer_seen", 5_000 - silentFor)
            .put("peer_status", status[if (side == "offer") "join" else "offer"])
            .put(
                "status",
                when {
                    confirmed.size == 2 -> "active"
                    expired -> "expired"
                    now.has("offer_key") -> "revealed"
                    now.has("join_key") -> "joined"
                    else -> "waiting"
                }
            )
    }
}

/** Up to where both owners look at a number. */
suspend fun compare(home: Phone, away: Phone): Pair<Pairing.State, Pairing.State> {
    val waiting = home.pairing.offer() as Pairing.State.Waiting
    assertEquals(Pairing.State.Connecting, away.pairing.join(waiting.code))
    val atHome = home.pairing.state()
    return atHome to away.pairing.state()
}

suspend fun pair(home: Phone, away: Phone) {
    compare(home, away)
    home.pairing.confirm()
    away.pairing.confirm()
    home.pairing.state()
}
