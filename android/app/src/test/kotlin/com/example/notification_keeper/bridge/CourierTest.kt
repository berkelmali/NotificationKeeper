package com.example.notification_keeper.bridge

import com.example.notification_keeper.bridge.RemoteEvent.Call.State
import kotlinx.coroutines.async
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/** Events between two paired phones, over a connection that comes and goes. */
@RunWith(RobolectricTestRunner::class)
class CourierTest {
    private val server = MemoryServer()
    private val home = Phone("home") { server.phone("offer") }
    private val away = Phone("away") { server.phone("join") }
    private val code = RemoteEvent.Sms("com.sms", "Banka", "Doğrulama kodunuz: 482913 👋", 5)

    @Before
    fun paired() = runBlocking { pair(home, away) }

    @Test
    fun `every kind of event arrives as it was`() = runBlocking {
        val events = listOf(
            code,
            RemoteEvent.Note("com.chat", "Sohbet", "Ayşe", "Selam \"canım\"\n/ 🙂", "Ayşe", "msg", 6),
            RemoteEvent.Note("com.chat", null, null, null, null, null, 7),
            RemoteEvent.Call("com.phone", "Annem", State.RINGING, 8),
            RemoteEvent.Call("com.phone", null, State.MISSED, 8),
            RemoteEvent.LowBattery(14, 9),
            RemoteEvent.Test(10),
        )
        for (event in events) {
            home.now++
            assertTrue(home.courier.put(event))
        }
        assertTrue(home.courier.deliver())
        assertFalse(server.events.any { it.third.contains("482913") || it.third.contains("Banka") })
        assertEquals("one push for all of them", listOf("join"), server.woken)
        assertEquals(events.size, away.courier.fetch())
        assertEquals(events, away.inbox)
        assertTrue(server.events.isEmpty())
        assertEquals(0, home.courier.fetch())
        // And the other way.
        away.courier.put(code)
        away.courier.deliver()
        home.courier.fetch()
        assertEquals(listOf(code), home.inbox)
    }

    @Test
    fun `without a connection it waits, for a day`() = runBlocking {
        server.offline = true
        home.courier.put(code.copy(text = "old"))
        assertFalse(home.courier.deliver())
        home.now += 23 * 3_600_000L
        home.courier.put(code)
        assertFalse(home.courier.deliver())
        home.now += 2 * 3_600_000L
        server.offline = false
        assertTrue(home.courier.deliver())
        away.courier.fetch()
        assertEquals(listOf(code), away.inbox)
    }

    @Test
    fun `an answer that gets lost makes no second event`() = runBlocking {
        home.courier.put(code)
        server.deaf = true
        assertFalse(home.courier.deliver())
        assertEquals(1, server.events.size)
        server.deaf = false
        assertTrue(home.courier.deliver())
        assertEquals(1, server.events.size)
        assertEquals(1, server.woken.size)
        away.courier.fetch()
        assertEquals(listOf(code), away.inbox)
    }

    @Test
    fun `a test says whether the other phone has it`() = runBlocking {
        val arriving = async { home.courier.test() }
        while (server.events.isEmpty()) delay(10)
        away.courier.fetch()
        assertEquals(Courier.Outcome.ARRIVED, arriving.await())
        assertEquals(listOf(RemoteEvent.Test(home.now)), away.inbox)

        assertEquals("nobody asks for it", Courier.Outcome.SENT, home.courier.test(patience = 50))
        server.events.clear()

        server.offline = true
        assertEquals(Courier.Outcome.OFFLINE, home.courier.test())
        server.offline = false
        home.courier.deliver()
        assertTrue("it does not come after all, tomorrow", server.events.isEmpty())

        away.pairing.leave()
        assertEquals(Courier.Outcome.ENDED, home.courier.test())
        assertFalse(home.pairing.isPaired)
    }

    @Test
    fun `the other phone is woken later when it could not be at once`() = runBlocking {
        home.courier.put(code)
        home.courier.deliver()
        server.woken.clear()
        home.store.owesWaking = true
        assertTrue(home.courier.deliver())
        assertEquals(listOf("join"), server.woken)
        home.courier.deliver()
        assertEquals("and not for nothing", 1, server.woken.size)
    }

    @Test
    fun `what cannot be read or kept does not hold up the rest`() = runBlocking {
        server.events += Triple("offer", "made up", "1.AAAA")
        home.courier.put(code)
        home.courier.deliver()
        // An event passed off as another one.
        server.events += Triple("offer", "copied", server.events.last().third)
        assertEquals(3, away.courier.fetch())
        assertEquals(listOf(code), away.inbox)
        assertTrue(server.events.isEmpty())

        val full = Courier(away.server, away.store, away.vault, away.pairing, { away.dao }) { _, event ->
            if (event == code) throw IllegalStateException("the storage is full")
            away.inbox += event
        }
        away.inbox.clear()
        home.courier.put(code)
        home.now++
        home.courier.put(RemoteEvent.LowBattery(9, 1))
        home.courier.deliver()
        assertEquals(1, full.fetch())
        assertEquals("it is still there for the next time", 1, server.events.size)
        away.courier.fetch()
        assertEquals(listOf(RemoteEvent.LowBattery(9, 1), code), away.inbox)
    }

    @Test
    fun `what happens in one and the same moment goes in order`() = runBlocking {
        val events = List(12) { code.copy(text = "$it") }
        for (event in events) home.courier.put(event)
        home.courier.deliver()
        away.courier.fetch()
        assertEquals(events, away.inbox)
    }

    @Test
    fun `an event waits on the server while the key cannot be used`() = runBlocking {
        home.courier.put(code)
        home.courier.deliver()
        val key = away.vault.receiveKey
        // Is there, and refuses to work.
        away.vault.receiveKey = MemoryVault.key(ByteArray(5))
        runCatching { away.courier.fetch() }
        assertEquals(1, server.events.size)
        away.vault.receiveKey = key
        away.courier.fetch()
        assertEquals(listOf(code), away.inbox)
    }

    @Test
    fun `a text of any length and kind fits`() = runBlocking {
        for (text in listOf("ş".repeat(9_000), "👋".repeat(9_000), "漢".repeat(9_000), "\u0001".repeat(9_000), "/".repeat(9_000))) {
            home.courier.put(RemoteEvent.Note("app", text, text, text, text, text, 1))
        }
        assertTrue(home.courier.deliver())
        assertEquals(5, away.courier.fetch())
        assertTrue(away.inbox.all { (it as RemoteEvent.Note).text!!.length >= 700 })
    }

    @Test
    fun `nothing goes to a phone that shows nothing, or from one that does not send`() = runBlocking {
        away.store.self = PhoneStatus(name = "Yanımdaki", receives = false)
        away.pairing.checkIn()
        home.pairing.state()
        assertFalse(home.courier.put(code))
        away.store.describe { it.copy(receives = true) }
        away.now++
        away.pairing.checkIn()
        home.pairing.state()
        assertTrue(home.courier.put(code))
        home.store.describe { it.copy(sends = false) }
        assertFalse(home.courier.put(code))
        away.store.describe { it.copy(receives = false) }
        home.courier.deliver()
        assertEquals(0, away.courier.fetch())
    }

    @Test
    fun `a pair that is over takes what was waiting with it`() = runBlocking {
        server.offline = true
        home.courier.put(code)
        home.pairing.leave()
        assertFalse(home.courier.put(code))
        server.offline = false
        // The other phone hears of it when it wants to send something.
        away.courier.put(code)
        home.pairing.state()
        away.courier.deliver()
        assertFalse(away.pairing.isPaired)
        assertTrue(server.events.isEmpty())
    }

    @Test
    fun `what a newer version sends is let pass`() {
        assertNull(RemoteEvent.of("""{"kind":"location","at":1}"""))
        assertNull(RemoteEvent.of("""{"kind":"call","app":"a","state":"HELD","at":1}"""))
        assertNull(RemoteEvent.of("nonsense"))
    }
}
