package com.example.notification_keeper.bridge

import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import org.json.JSONObject

/**
 * Pairing two phones, one step at a time (see [Handshake] for why these steps).
 *
 * A pairing under way is only in memory: closing the app ends it, and it is done
 * again within a minute. What is agreed is written down when the owner has said
 * that the numbers match, not before.
 */
class Pairing(
    private val server: BridgeServer,
    private val store: BridgeStore,
    private val vault: KeyVault,
    /** The keys are gone: what was sealed with them is of no use to anybody. */
    private val onEnd: suspend () -> Unit = {},
    /** The two were paired, and are no longer, without this phone's owner having said so. */
    private val onLost: suspend (peer: PhoneStatus?) -> Unit = {},
    private val clock: () -> Long = System::currentTimeMillis,
) {
    sealed class State {
        object Unpaired : State()

        /** Showing a code, for the other phone to enter by [until]. */
        data class Waiting(val code: String, val until: Long) : State()

        /** The phones have found each other. */
        object Connecting : State()

        /** The owner is to compare [number] with the one on the other phone. */
        data class Comparing(val number: String) : State()

        /** Confirmed here, not on the other phone yet. */
        data class Confirmed(val number: String?) : State()

        /** [seen] is when the server last heard of the other phone, by this phone's clock. */
        data class Paired(val self: PhoneStatus, val peer: PhoneStatus?, val seen: Long?) : State()

        /** It came to nothing. The next step starts from [Unpaired]. */
        data class Failed(val why: Reason) : State()
    }

    enum class Reason {
        WRONG_CODE, TOO_MANY, EXPIRED,

        /** The other phone, or its owner, broke it off. */
        ENDED,

        /** What was exchanged does not fit together: somebody may be in between. */
        TAMPERED,
    }

    private class Attempt(val side: Handshake.Side, val half: Handshake.Half) {
        var pairId = ""
        var commitment = ByteArray(0)
        var code = ""
        var until = 0L

        // Settled once: a key that changes after ours was shown is not looked at.
        var agreed: Handshake.Agreed? = null
    }

    private val lock = Mutex()
    private var attempt: Attempt? = null

    val isPaired get() = attempt == null && store.pair != null && !store.leaving

    /** Asks for a code to show here. */
    suspend fun offer(): State = lock.withLock {
        store.pair?.let { return refresh() }
        finishLeaving()
        val started = Attempt(Handshake.Side.OFFER, Handshake.start())
        started.commitment = Handshake.commitment(started.half.share)
        val commitment = JSONObject().put("commitment", Envelope.encode(started.commitment))
        var answer = server.call("start_pairing", commitment)
        if (answer.getString("status") == "already_paired") {
            // The server knows of a pair this phone has no keys for (any more).
            server.call("leave_pair")
            answer = server.call("start_pairing", commitment)
        }
        if (answer.getString("status") != "waiting") return State.Failed(Reason.TOO_MANY)
        started.pairId = answer.getString("pair_id")
        started.code = answer.getString("code")
        started.until = answer.getLong("expires_at")
        attempt = started
        State.Waiting(started.code, started.until)
    }

    /** Enters the code the other phone shows. */
    suspend fun join(code: String): State = lock.withLock {
        store.pair?.let { return refresh() }
        finishLeaving()
        val digits = code.filter { it in '0'..'9' }
        if (digits.length != 6) return State.Failed(Reason.WRONG_CODE)
        val started = Attempt(Handshake.Side.JOIN, Handshake.start())
        val share = started.half.share
        val entered = JSONObject().put("code", digits)
            .put("public_key", Envelope.encode(share.publicKey)).put("nonce", Envelope.encode(share.nonce))
        var answer = server.call("join_pairing", entered)
        if (answer.getString("status") == "already_paired") {
            server.call("leave_pair")
            answer = server.call("join_pairing", entered)
        }
        when (answer.getString("status")) {
            "joined" -> {
                started.pairId = answer.getString("pair_id")
                started.commitment = Envelope.decode(answer.getString("commitment"))
                attempt = started
                State.Connecting
            }
            "wrong_code" -> State.Failed(Reason.WRONG_CODE)
            else -> State.Failed(Reason.TOO_MANY)
        }
    }

    /** Where things stand; takes the next step if the other phone has taken its own. */
    suspend fun state(): State = lock.withLock { refresh() }

    /** The owner says the numbers are the same. */
    suspend fun confirm(): State = lock.withLock {
        val current = attempt ?: return refresh()
        val agreed = current.agreed ?: return refresh()
        // Kept first: should this phone be switched off now, it is still paired later.
        vault.keep(agreed.sendKey, agreed.receiveKey)
        store.peer = null
        store.pair = BridgeStore.Pair(current.pairId, current.side, clock())
        follow(server.call("confirm_pairing"), again = true)
    }

    /** Says the numbers differ, gives up a pairing, or unpairs. This phone forgets the keys at once, server or not. */
    suspend fun leave(): State = lock.withLock {
        // Also when it cannot be read: this is the way out of a pair that no longer works.
        val known = attempt != null || store.hasPair
        end()
        if (known) store.leaving = true
        try {
            finishLeaving()
        } catch (e: BridgeServer.Unreachable) {
            // Told as soon as there is a connection (see finishLeaving).
        }
        State.Unpaired
    }

    /** Tells the other phone how this one is, and hears how the other one is. */
    suspend fun checkIn(pushToken: String? = null): State = lock.withLock {
        finishLeaving()
        val pair = store.pair ?: return State.Unpaired
        val key = vault.sendKey ?: return broken(Reason.ENDED)
        val status = store.describe { it.copy(at = clock()) }
        val arguments = JSONObject().put("status", Envelope.seal(key, pair.id, PhoneStatus.ID, status.toJson().toString()))
        if (pushToken != null) arguments.put("push_token", pushToken)
        follow(server.call("check_in", arguments))
    }

    // --- The steps ---

    private suspend fun refresh(): State {
        finishLeaving()
        if (attempt == null && store.pair == null) return State.Unpaired
        return follow(server.call("pairing_state"))
    }

    private suspend fun follow(answer: JSONObject, again: Boolean = false): State {
        val status = answer.getString("status")
        val current = attempt
        val pair = store.pair
        val expected = current?.pairId ?: pair?.id
        if (status == "none" || answer.optString("pair_id") != expected) {
            val peer = store.peer
            val wasPaired = pair != null && current == null
            end()
            if (wasPaired) onLost(peer)
            return State.Failed(Reason.ENDED)
        }
        if (status == "expired") {
            end()
            return State.Failed(Reason.EXPIRED)
        }
        if (status == "active") {
            // Not without this phone's own yes: the server cannot say it for the owner.
            if (pair == null) return broken(Reason.TAMPERED)
            attempt = null
            return paired(pair, answer)
        }
        if (pair != null) {
            // The yes did not get through the last time.
            if (!answer.optBoolean("confirmed") && !again) return follow(server.call("confirm_pairing"), again = true)
            return State.Confirmed(current?.agreed?.number)
        }
        if (current == null) return State.Unpaired
        return when (current.side) {
            Handshake.Side.OFFER -> asOffer(current, answer)
            Handshake.Side.JOIN -> asJoin(current, answer)
        }
    }

    private suspend fun asOffer(current: Attempt, answer: JSONObject): State {
        if (current.agreed == null) {
            val theirs = share(answer, "join") ?: return State.Waiting(current.code, current.until)
            // Settled before our own key is shown: what comes after that changes nothing.
            agree(current, theirs) ?: return broken(Reason.TAMPERED)
        }
        if (answer.isNull("offer_key")) {
            val mine = current.half.share
            val shown = server.call(
                "reveal_pairing",
                JSONObject().put("public_key", Envelope.encode(mine.publicKey)).put("nonce", Envelope.encode(mine.nonce))
            )
            if (shown.isNull("offer_key")) return State.Connecting
        }
        return State.Comparing(current.agreed!!.number)
    }

    private suspend fun asJoin(current: Attempt, answer: JSONObject): State {
        if (current.agreed == null) {
            val theirs = share(answer, "offer") ?: return State.Connecting
            agree(current, theirs) ?: return broken(Reason.TAMPERED)
        }
        return State.Comparing(current.agreed!!.number)
    }

    private fun agree(current: Attempt, theirs: Handshake.Share): Handshake.Agreed? = try {
        Handshake.agree(current.side, current.half, theirs, current.commitment, current.pairId).also { current.agreed = it }
    } catch (e: Handshake.Refused) {
        null
    }

    private fun share(answer: JSONObject, side: String): Handshake.Share? =
        if (answer.isNull("${side}_key") || answer.isNull("${side}_nonce")) null
        else try {
            Handshake.Share(Envelope.decode(answer.getString("${side}_key")), Envelope.decode(answer.getString("${side}_nonce")))
        } catch (e: IllegalArgumentException) {
            Handshake.Share(ByteArray(0), ByteArray(0))
        }

    private suspend fun paired(pair: BridgeStore.Pair, answer: JSONObject): State {
        val key = vault.receiveKey ?: return broken(Reason.ENDED)
        val sealed = if (answer.isNull("peer_status")) null else answer.getString("peer_status")
        val news = sealed?.let { Envelope.open(key, pair.id, PhoneStatus.ID, it) }?.let { PhoneStatus.of(JSONObject(it)) }
        // The server can hold a status back, but not bring an old one again.
        if (news != null && news.at > (store.peer?.at ?: -1)) store.peer = news
        val seen = if (answer.isNull("peer_seen")) null else clock() - (answer.getLong("now") - answer.getLong("peer_seen"))
        return State.Paired(store.self, store.peer, seen)
    }

    /** The server's idea of the pair and this phone's do not go together: over, on both sides. */
    private suspend fun broken(why: Reason): State {
        val peer = store.peer
        val wasPaired = attempt == null && store.pair != null
        end()
        store.leaving = true
        if (wasPaired) onLost(peer)
        try {
            finishLeaving()
        } catch (e: BridgeServer.Unreachable) {
            // Later.
        }
        return State.Failed(why)
    }

    private suspend fun end() {
        attempt = null
        store.forgetPair()
        onEnd()
    }

    private suspend fun finishLeaving() {
        if (!store.leaving) return
        server.call("leave_pair")
        store.leaving = false
    }
}
