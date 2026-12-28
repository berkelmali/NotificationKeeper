package com.example.notification_keeper.bridge

import android.util.Log
import com.example.notification_keeper.data.dao.BridgeDao
import com.example.notification_keeper.data.entity.OutgoingEvent
import kotlinx.coroutines.delay
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withTimeoutOrNull
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID
import javax.crypto.SecretKey

/**
 * Takes events to the other phone and brings its own.
 *
 * What is to go is written down first, sealed, and stays there until the server
 * has it. What comes is only taken off the server once it is kept here. An event
 * that is sent or fetched twice for want of an answer has the same id both times.
 */
class Courier(
    private val server: BridgeServer,
    private val store: BridgeStore,
    private val vault: KeyVault,
    private val pairing: Pairing,
    private val dao: () -> BridgeDao,
    private val clock: () -> Long = System::currentTimeMillis,
    private val arrived: suspend (id: String, event: RemoteEvent) -> Unit,
) {
    private val sending = Mutex()
    private val fetching = Mutex()

    /** Not to a phone that shows nothing: it would never fetch it. */
    val isSending get() = pairing.isPaired && store.self.sends && store.peer?.receives != false

    /** Whether [event] was put with what waits to be sent. */
    suspend fun put(event: RemoteEvent): Boolean = enqueue(event) != null

    /** The id it goes by, or null when nothing goes from here. */
    private suspend fun enqueue(event: RemoteEvent): String? {
        if (!isSending) return null
        val pair = store.pair ?: return null
        val key = vault.sendKey ?: return null
        val id = UUID.randomUUID().toString()
        dao().enqueue(OutgoingEvent(id, seal(key, pair.id, id, event), clock()))
        return id
    }

    /** What came of a [test]. */
    enum class Outcome {
        /** The other phone has it. */
        ARRIVED,

        /** The server has it, and the other phone has not asked for it yet. */
        SENT,
        OFFLINE,

        /** There is no pair any more, or nothing goes from here. */
        ENDED,
    }

    /** Sends something that only says that it is there, and waits for up to [patience] to see it taken. */
    suspend fun test(patience: Long = PATIENCE_MS): Outcome {
        val id = enqueue(RemoteEvent.Test(clock())) ?: return Outcome.ENDED
        if (!deliver()) {
            // Tomorrow nobody would know what it is about.
            dao().sent(id)
            return Outcome.OFFLINE
        }
        return try {
            withTimeoutOrNull(patience) {
                while (pairing.isPaired && server.isWaiting(id)) delay(LOOK_MS)
                // With the pair goes everything that waits.
                if (pairing.state() is Pairing.State.Paired) Outcome.ARRIVED else Outcome.ENDED
            } ?: Outcome.SENT
        } catch (e: BridgeServer.Unreachable) {
            Outcome.SENT
        }
    }

    private fun seal(key: SecretKey, pairId: String, id: String, event: RemoteEvent): String {
        var fitting = event
        while (true) {
            val body = Envelope.seal(key, pairId, id, fitting.toJson().toString())
            if (body.length <= MAX_BODY || fitting.shorter() == fitting) return body
            fitting = fitting.shorter()
        }
    }

    /** Sends what waits. False when it is worth trying again later. */
    suspend fun deliver(): Boolean = sending.withLock {
        if (!pairing.isPaired) return true
        val dao = dao()
        dao.dropOlderThan(clock() - DAY_MS)
        try {
            var batch = dao.waiting(BATCH)
            while (batch.isNotEmpty()) {
                for (event in batch) {
                    if (!send(event)) {
                        // The server knows of no pair: either it is over, or the other owner has yet to say yes.
                        pairing.state()
                        return true
                    }
                }
                batch = dao.waiting(BATCH)
            }
            if (store.owesWaking) wake()
            true
        } catch (e: BridgeServer.Unreachable) {
            false
        } catch (e: BridgeServer.Rejected) {
            Log.w(TAG, "Not sent: ${e.message}")
            false
        }
    }

    private suspend fun send(event: OutgoingEvent): Boolean {
        val status = try {
            server.call("send_event", JSONObject().put("id", event.id).put("body", event.body)).getString("status")
        } catch (e: BridgeServer.Rejected) {
            if (e.code != BAD_REQUEST) throw e
            // This one will never pass, and must not hold up the rest.
            Log.w(TAG, "Dropped an event the server does not take")
            dao().sent(event.id)
            return true
        }
        if (status != "sent") return false
        store.owesWaking = true
        dao().sent(event.id)
        return true
    }

    private suspend fun wake() {
        try {
            server.wake()
        } catch (e: BridgeServer.Rejected) {
            // The project has no such function: the other phone asks by itself now and then.
            Log.w(TAG, "Nobody woken: ${e.message}")
        }
        store.owesWaking = false
    }

    /** Brings what waits for this phone; says how many there were. */
    suspend fun fetch(): Int = fetching.withLock {
        if (!pairing.isPaired || !store.self.receives) return 0
        val tried = mutableSetOf<String>()
        var count = 0
        while (true) {
            val pair = store.pair ?: break
            val key = vault.receiveKey ?: break
            val events = server.call("waiting_events").getJSONArray("events")
            val done = JSONArray()
            for (i in 0 until events.length()) {
                val id = events.getJSONObject(i).getString("id")
                if (!tried.add(id)) continue
                try {
                    val event = Envelope.open(key, pair.id, id, events.getJSONObject(i).getString("body"))?.let(RemoteEvent::of)
                    // Not from the other phone, or from a newer version of the app: it goes unseen.
                    if (event == null) Log.w(TAG, "An event that cannot be read") else arrived(id, event)
                    done.put(id)
                    count++
                } catch (e: Exception) {
                    // It stays on the server, and is tried again with the next fetch.
                    Log.e(TAG, "An event was not kept", e)
                }
            }
            if (done.length() == 0) break
            server.call("received_events", JSONObject().put("ids", done))
        }
        count
    }

    private companion object {
        const val TAG = "Courier"
        const val DAY_MS = 24 * 60 * 60_000L
        const val BATCH = 20

        /** What the server takes (see "events" in supabase/migrations). */
        const val MAX_BODY = 16_384
        const val BAD_REQUEST = 400

        /** One that is not woken asks twice a minute. */
        const val PATIENCE_MS = 45_000L
        const val LOOK_MS = 1_000L
    }
}
