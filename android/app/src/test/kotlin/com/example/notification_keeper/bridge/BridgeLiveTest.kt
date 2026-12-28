package com.example.notification_keeper.bridge

import com.example.notification_keeper.bridge.Pairing.State
import kotlinx.coroutines.runBlocking
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import java.util.UUID

/**
 * Two phones over a real server: the app's own client, HTTP, and the schema of
 * supabase/migrations. Runs when BRIDGE_TEST_URL says where one is (npm run serve
 * in supabase/tests).
 */
@RunWith(RobolectricTestRunner::class)
class BridgeLiveTest {
    private val url = System.getenv("BRIDGE_TEST_URL").orEmpty()

    @Test
    fun `two phones pair and pass a code on`() = runBlocking {
        assumeTrue(url.isNotEmpty())
        val home = Phone("home") { SupabaseServer(url, "key", it) }
        val away = Phone("away") { SupabaseServer(url, "key", it) }

        val code = (home.pairing.offer() as State.Waiting).code
        assertEquals(State.Failed(Pairing.Reason.WRONG_CODE), away.pairing.join(if (code == "000000") "111111" else "000000"))
        assertEquals(State.Connecting, away.pairing.join(code))
        val atHome = home.pairing.state()
        assertTrue(atHome is State.Comparing)
        assertEquals(atHome, away.pairing.state())
        home.pairing.confirm()
        assertTrue(away.pairing.confirm() is State.Paired)

        home.store.self = PhoneStatus("Evdeki Cihaz", battery = 14)
        assertTrue(home.pairing.checkIn() is State.Paired)
        assertEquals("Evdeki Cihaz", (away.pairing.state() as State.Paired).peer?.name)

        val id = UUID.randomUUID().toString()
        val text = "Doğrulama kodunuz: 482913"
        val pair = home.store.pair!!.id
        home.server.call("send_event", JSONObject().put("id", id).put("body", Envelope.seal(home.vault.sendKey!!, pair, id, text)))
        val event = away.server.call("waiting_events").getJSONArray("events").getJSONObject(0)
        assertEquals(text, Envelope.open(away.vault.receiveKey!!, pair, event.getString("id"), event.getString("body")))
        assertEquals(1, away.server.call("received_events", JSONObject().put("ids", JSONArray(listOf(id)))).getInt("removed"))

        away.pairing.leave()
        assertEquals(State.Failed(Pairing.Reason.ENDED), home.pairing.state())
    }
}
