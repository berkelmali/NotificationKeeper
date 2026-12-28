package com.example.notification_keeper.bridge

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import java.security.InvalidKeyException

/**
 * What only a phone has: the Android Keystore, and its own idea of elliptic curves.
 * It replaces the keys of a pair, so not on a phone that is paired.
 */
@RunWith(AndroidJUnit4::class)
class KeystoreVaultTest {
    private val context = InstrumentationRegistry.getInstrumentation().targetContext

    @After
    fun forget() = KeystoreVault.forget()

    @Test
    fun twoPhonesAgreeAndTheKeystoreSealsWithIt() {
        val home = Handshake.start()
        val away = Handshake.start()
        val commitment = Handshake.commitment(home.share)
        val a = Handshake.agree(Handshake.Side.OFFER, home, away.share, commitment, "pair")
        val b = Handshake.agree(Handshake.Side.JOIN, away, home.share, commitment, "pair")
        assertEquals(a.number, b.number)

        // One phone's sending key and the other one's receiving key, both in here.
        KeystoreVault.keep(a.sendKey, b.receiveKey)
        val text = "Doğrulama kodunuz: 482913 👋"
        val sealed = Envelope.seal(KeystoreVault.sendKey!!, "pair", "id", text)
        assertEquals(text, Envelope.open(KeystoreVault.receiveKey!!, "pair", "id", sealed))
        assertNull(Envelope.open(KeystoreVault.receiveKey!!, "pair", "other", sealed))
    }

    @Test
    fun aPointBesideTheCurveIsRefusedHereAsWell() {
        val home = Handshake.start()
        val share = Handshake.start().share
        val key = share.publicKey.copyOf().also { it[it.size - 1] = (it[it.size - 1].toInt() xor 1).toByte() }
        assertThrows(Handshake.Refused::class.java) {
            Handshake.agree(Handshake.Side.OFFER, home, Handshake.Share(key, share.nonce), Handshake.commitment(home.share), "pair")
        }
    }

    @Test
    fun theKeysCannotBeReadAndDoOnlyWhatTheyAreFor() {
        KeystoreVault.keep(ByteArray(32) { 1 }, ByteArray(32) { 2 })
        assertNull(KeystoreVault.sendKey!!.encoded)
        assertNull(KeystoreVault.receiveKey!!.encoded)
        val refused = assertThrows(KeyVault.Unreadable::class.java) { Envelope.seal(KeystoreVault.receiveKey!!, "pair", "id", "x") }
        assertTrue(refused.cause is InvalidKeyException)
        KeystoreVault.forget()
        assertNull(KeystoreVault.sendKey)
        assertNull(KeystoreVault.receiveKey)
    }

    @Test
    fun whatTheBridgeWritesDownIsThereAfterARestart() {
        val session = BridgeStore.Session("access", "refresh", 5)
        BridgeStore(context, KeystoreVault).session = session
        assertEquals(session, BridgeStore(context, KeystoreVault).session)
        assertNotNull(KeystoreVault.ownKey)
        BridgeStore(context, KeystoreVault).session = null
    }
}
