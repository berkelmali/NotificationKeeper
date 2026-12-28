package com.example.notification_keeper.bridge

import com.example.notification_keeper.bridge.Handshake.Side
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import java.io.File
import java.security.KeyFactory
import java.security.spec.PKCS8EncodedKeySpec
import javax.crypto.spec.SecretKeySpec

/**
 * The page for the iPhone speaks this protocol in another language (tools/bridge_iphone).
 * Both have to come to what the fixture says; supabase/tests/iphone.test.mjs is the other half.
 */
@RunWith(RobolectricTestRunner::class)
class HandshakeFixtureTest {
    private val fixture = JSONObject(File("../../supabase/tests/fixtures/handshake.json").readText())
    private val pairId = fixture.getString("pairId")
    private fun bytes(name: String) = Envelope.decode(fixture.getString(name))

    private fun half(side: String): Handshake.Half {
        val key = KeyFactory.getInstance("EC").generatePrivate(PKCS8EncodedKeySpec(bytes("${side}Private")))
        return Handshake.Half(key, Handshake.Share(bytes("${side}Key"), bytes("${side}Nonce")))
    }

    @Test
    fun `it comes to the same number and keys as the iPhone`() {
        val home = half("offer")
        val away = half("join")
        val commitment = Handshake.commitment(home.share)
        assertEquals(fixture.getString("commitment"), Envelope.encode(commitment))
        val atHome = Handshake.agree(Side.OFFER, home, away.share, commitment, pairId)
        val withMe = Handshake.agree(Side.JOIN, away, home.share, commitment, pairId)
        for (agreed in listOf(atHome, withMe)) assertEquals(fixture.getString("number"), agreed.number)
        assertEquals(fixture.getString("offerToJoin"), Envelope.encode(atHome.sendKey))
        assertEquals(fixture.getString("joinToOffer"), Envelope.encode(atHome.receiveKey))

        val key = SecretKeySpec(withMe.receiveKey, "AES")
        assertEquals(fixture.getString("text"), Envelope.open(key, pairId, fixture.getString("eventId"), fixture.getString("fromAndroid")))
    }

    @Test
    fun `an event carries its code, for a phone that cannot find it itself`() {
        fun code(event: RemoteEvent) = event.toJson().opt("code")
        assertEquals("482913", code(RemoteEvent.Sms("sms", "Banka", "Doğrulama kodunuz: 482913", 1)))
        assertEquals(null, code(RemoteEvent.Sms("sms", "Ada", "Saat 1930'da orada ol", 1)))
        val note = RemoteEvent.Note("app", "App", "Your code", "Code: 5521", null, null, 1)
        assertEquals("5521", code(note))
        assertEquals(null, code(note.copy(category = "call")))
        assertEquals(note, RemoteEvent.of(note.toJson().toString()))
    }
}
