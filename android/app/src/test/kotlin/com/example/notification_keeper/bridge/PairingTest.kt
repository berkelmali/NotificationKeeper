package com.example.notification_keeper.bridge

import com.example.notification_keeper.bridge.Pairing.Reason
import com.example.notification_keeper.bridge.Pairing.State
import kotlinx.coroutines.runBlocking
import org.json.JSONObject
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class PairingTest {
    private val server = MemoryServer()
    private val home = Phone("home") { server.phone("offer") }
    private val away = Phone("away") { server.phone("join") }

    private suspend fun compare() = compare(home, away)

    private suspend fun pair() = pair(home, away)

    private fun assertForgotten(phone: Phone) {
        assertNull(phone.store.pair)
        assertNull(phone.vault.sendKey)
        assertNull(phone.vault.receiveKey)
        assertFalse(phone.pairing.isPaired)
    }

    @Test
    fun `two phones pair, and can read each other from then on`() = runBlocking {
        assertEquals(State.Unpaired, home.pairing.state())
        assertEquals("nothing goes out before the owner wants to pair", emptyList<String>(), server.calls)

        val waiting = home.pairing.offer()
        assertEquals(State.Waiting("012345", 99), waiting)
        assertEquals(waiting, home.pairing.state())
        assertEquals(State.Connecting, away.pairing.join(" 012 345 "))
        assertEquals("the first phone has not shown its key yet", State.Connecting, away.pairing.state())
        val number = (home.pairing.state() as State.Comparing).number
        assertEquals(State.Comparing(number), away.pairing.state())

        assertEquals(State.Confirmed(number), home.pairing.confirm())
        assertEquals(State.Confirmed(number), home.pairing.state())
        assertTrue(away.pairing.confirm() is State.Paired)
        assertTrue(home.pairing.state() is State.Paired)

        assertArrayEquals(home.vault.sendKey!!.encoded, away.vault.receiveKey!!.encoded)
        assertArrayEquals(home.vault.receiveKey!!.encoded, away.vault.sendKey!!.encoded)
        assertTrue(home.pairing.isPaired && away.pairing.isPaired)
    }

    @Test
    fun `a server in between is given away by the numbers`() = runBlocking {
        val toHome = Handshake.start()
        val toAway = Handshake.start()
        fun JSONObject.show(side: String, share: Handshake.Share) {
            if (has("${side}_key")) put("${side}_key", Envelope.encode(share.publicKey)).put("${side}_nonce", Envelope.encode(share.nonce))
        }
        server.meddle = { side, answer ->
            if (side == "offer") answer.show("join", toHome.share)
            else {
                answer.show("offer", toAway.share)
                if (answer.has("commitment")) answer.put("commitment", Envelope.encode(Handshake.commitment(toAway.share)))
            }
        }
        val (atHome, atAway) = compare()
        assertNotEquals((atHome as State.Comparing).number, (atAway as State.Comparing).number)
    }

    @Test
    fun `a key that is not the one committed to ends it`() = runBlocking {
        val other = Handshake.start().share
        server.meddle = { side, answer -> if (side == "join" && answer.has("offer_key")) answer.put("offer_key", Envelope.encode(other.publicKey)) }
        val (_, atAway) = compare()
        assertEquals(State.Failed(Reason.TAMPERED), atAway)
        assertForgotten(away)
        assertNull("the other phone hears of it", server.pair)
    }

    @Test
    fun `a key changed after the first phone showed its own is not looked at`() = runBlocking {
        val (atHome, _) = compare()
        val late = Handshake.start().share
        server.meddle = { side, answer ->
            if (side == "offer") answer.put("join_key", Envelope.encode(late.publicKey)).put("join_nonce", Envelope.encode(late.nonce))
        }
        assertEquals(atHome, home.pairing.state())
    }

    @Test
    fun `the server cannot say yes for the owner`() = runBlocking {
        compare()
        server.confirmed += listOf("offer", "join")
        assertEquals(State.Failed(Reason.TAMPERED), home.pairing.state())
        assertForgotten(home)
    }

    @Test
    fun `different numbers, and nothing is left of it on either phone`() = runBlocking {
        compare()
        assertEquals(State.Unpaired, home.pairing.leave())
        assertEquals(State.Failed(Reason.ENDED), away.pairing.state())
        assertEquals(State.Unpaired, away.pairing.state())
        assertForgotten(home)
        assertForgotten(away)
    }

    @Test
    fun `a wrong code, too many of them, and one that ran out`() = runBlocking {
        assertEquals(State.Failed(Reason.WRONG_CODE), away.pairing.join("12"))
        assertEquals("not worth asking the server", emptyList<String>(), server.calls)
        assertEquals(State.Failed(Reason.WRONG_CODE), away.pairing.join("111111"))
        server.meddle = { _, answer -> answer.put("status", "too_many") }
        assertEquals(State.Failed(Reason.TOO_MANY), away.pairing.join("111111"))
        server.meddle = { _, _ -> }
        home.pairing.offer()
        server.expired = true
        assertEquals(State.Failed(Reason.EXPIRED), home.pairing.state())
        assertEquals(State.Unpaired, home.pairing.state())
    }

    @Test
    fun `a yes that did not get through is said again`() = runBlocking {
        compare()
        away.pairing.confirm()
        server.offline = true
        assertThrows(BridgeServer.Unreachable::class.java) { runBlocking { home.pairing.confirm() } }
        server.offline = false
        home.restart()
        assertTrue(home.pairing.state() is State.Paired)
        assertTrue(home.pairing.isPaired)
    }

    @Test
    fun `a pair outlives the app, an unfinished pairing does not`() = runBlocking {
        compare()
        home.restart()
        assertEquals(State.Unpaired, home.pairing.state())
        home.pairing.leave()
        server.pair = null
        away.pairing.state()
        pair()
        home.restart()
        assertTrue(home.pairing.state() is State.Paired)
    }

    @Test
    fun `unpairing without a connection forgets the keys now and tells the server later`() = runBlocking {
        pair()
        server.offline = true
        assertEquals(State.Unpaired, home.pairing.leave())
        assertForgotten(home)
        server.offline = false
        home.restart()
        assertEquals(State.Unpaired, home.pairing.state())
        assertEquals(State.Failed(Reason.ENDED), away.pairing.state())
        assertForgotten(away)
    }

    @Test
    fun `the phones tell each other how they are`() = runBlocking {
        pair()
        home.store.self = PhoneStatus(name = "Evdeki Cihaz", receives = false, battery = 14)
        home.now = 1_000
        home.pairing.checkIn()
        assertFalse(server.status.getValue("offer").contains("Evdeki"))
        away.now = 50_000
        val seen = away.pairing.state() as State.Paired
        assertEquals(PhoneStatus("Evdeki Cihaz", sends = true, receives = false, battery = 14, at = 1_000), seen.peer)
        assertEquals("three seconds ago, whatever the clocks say", 47_000L, seen.seen)

        // The server brings back an older one, or one phone's own.
        val old = server.status.getValue("offer")
        home.store.self = home.store.self.copy(battery = 80)
        home.now = 2_000
        home.pairing.checkIn()
        away.pairing.state()
        server.status["offer"] = old
        assertEquals(80, (away.pairing.state() as State.Paired).peer?.battery)
        away.pairing.checkIn()
        server.status["offer"] = server.status.getValue("join")
        assertEquals("Evdeki Cihaz", (away.pairing.state() as State.Paired).peer?.name)
    }

    @Test
    fun `on a phone without the keys the pair is over`() = runBlocking {
        pair()
        home.vault.forget()
        assertEquals(State.Failed(Reason.ENDED), home.pairing.state())
        assertNull(home.store.pair)
        // The settings came along to a new phone, the Keystore did not.
        away.vault.ownKey = MemoryVault().ownKey
        assertNull(away.store.pair)
        assertNull(away.store.session)
        assertEquals(State.Unpaired, away.pairing.state())
    }
}
