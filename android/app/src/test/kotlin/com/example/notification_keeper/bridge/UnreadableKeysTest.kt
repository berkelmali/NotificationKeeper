package com.example.notification_keeper.bridge

import com.example.notification_keeper.bridge.Pairing.State
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.shadows.ShadowSystemClock
import java.io.InputStream
import java.io.OutputStream
import java.security.Key
import java.security.KeyStore
import java.security.KeyStoreSpi
import java.security.Provider
import java.security.Security
import java.security.UnrecoverableKeyException
import java.security.cert.Certificate
import java.time.Duration
import java.util.Collections
import java.util.Date
import javax.crypto.SecretKey

/**
 * The Keystore is a service of its own, and now and then it does not answer: just
 * after the phone was switched on, or when many apps ask at once. A key that
 * cannot be read at the moment is not a key that is gone.
 */
@RunWith(RobolectricTestRunner::class)
class UnreadableKeysTest {
    private val server = MemoryServer()
    private val away = Phone("away") { server.phone("join") }
    private val context = Phone("home") { server.phone("offer") }.context
    private val store = BridgeStore(context, KeystoreVault)
    private val pairing = Pairing(server.phone("offer"), store, KeystoreVault)

    @Before
    fun install() {
        FakeKeystore.keys.clear()
        // Not made here: Java takes no maker of keys whose jar is not signed.
        FakeKeystore.keys["notification_keeper_bridge_own"] = MemoryVault().ownKey
        FakeKeystore.refusals = 0
        FakeKeystore.broken.clear()
        Security.addProvider(FakeKeystore())
        // It lives as long as the process, and remembers since when it could not read them.
        KeystoreVault.run { listOf(ownKey, sendKey, receiveKey) }
    }

    @After
    fun remove() = Security.removeProvider("AndroidKeyStore")

    private suspend fun pair() {
        pairing.offer()
        away.pairing.join("012345")
        pairing.state()
        away.pairing.state()
        pairing.confirm()
        away.pairing.confirm()
        assertTrue(pairing.state() is State.Paired)
    }

    @Test
    fun `what was written down is there again once the Keystore answers`() {
        val session = BridgeStore.Session("access", "refresh", 1)
        store.session = session
        FakeKeystore.refusals = Int.MAX_VALUE
        // "Later", and not "nothing there": that would make a new key, and a new user on the server.
        assertThrows(BridgeServer.Unreachable::class.java) { store.session }
        FakeKeystore.refusals = 0
        assertEquals(session, store.session)
    }

    @Test
    fun `a pair outlives a Keystore that does not answer`() = runBlocking {
        pair()
        val steps = listOf<suspend () -> Any?>({ pairing.state() }, { pairing.checkIn() }, { pairing.isPaired })
        for (step in steps) for (refusals in listOf(1, 2, 3, 4, 5, 7, 10, Int.MAX_VALUE)) {
            FakeKeystore.refusals = refusals
            runCatching { step() }
            FakeKeystore.refusals = 0
            assertNotNull(store.pair)
            assertTrue(pairing.state() is State.Paired)
            assertTrue(away.pairing.state() is State.Paired)
        }
    }

    @Test
    fun `one refusal is not even noticed`() = runBlocking {
        pair()
        FakeKeystore.refusals = 1
        assertTrue(pairing.state() is State.Paired)
    }

    @Test
    fun `a key that stays unreadable is gone, so that its owner can pair again`() = runBlocking {
        pair()
        FakeKeystore.broken += "notification_keeper_bridge_send"
        assertThrows(BridgeServer.Unreachable::class.java) { runBlocking { pairing.checkIn() } }
        ShadowSystemClock.advanceBy(Duration.ofMinutes(50))
        assertThrows(BridgeServer.Unreachable::class.java) { runBlocking { pairing.checkIn() } }
        assertNotNull(store.pair)
        ShadowSystemClock.advanceBy(Duration.ofMinutes(20))
        assertEquals(State.Failed(Pairing.Reason.ENDED), pairing.checkIn())
        assertNull(store.pair)
    }

    @Test
    fun `an hour counts from the last time the key could be read`() = runBlocking {
        pair()
        FakeKeystore.refusals = Int.MAX_VALUE
        assertThrows(BridgeServer.Unreachable::class.java) { runBlocking { pairing.checkIn() } }
        FakeKeystore.refusals = 0
        pairing.checkIn()
        ShadowSystemClock.advanceBy(Duration.ofHours(5))
        FakeKeystore.refusals = Int.MAX_VALUE
        assertThrows(BridgeServer.Unreachable::class.java) { runBlocking { pairing.checkIn() } }
        FakeKeystore.refusals = 0
        assertTrue(pairing.checkIn() is State.Paired)
    }

    /** Android's Keystore, as far as [KeystoreVault] uses it, with the next [refusals] questions left without an answer. */
    class FakeKeystore : Provider("AndroidKeyStore", 1.0, "for tests") {
        init {
            put("KeyStore.AndroidKeyStore", Store::class.java.name)
        }

        class Store : KeyStoreSpi() {
            override fun engineGetKey(alias: String, password: CharArray?): Key? {
                if (alias in broken || refusals > 0) {
                    if (refusals > 0) refusals--
                    throw UnrecoverableKeyException("Failed to obtain information about key")
                }
                return keys[alias]
            }

            override fun engineSetEntry(alias: String, entry: KeyStore.Entry, protection: KeyStore.ProtectionParameter?) {
                keys[alias] = (entry as KeyStore.SecretKeyEntry).secretKey
            }

            override fun engineDeleteEntry(alias: String) {
                keys.remove(alias)
            }

            override fun engineAliases() = Collections.enumeration(keys.keys)
            override fun engineContainsAlias(alias: String) = alias in keys
            override fun engineSize() = keys.size
            override fun engineIsKeyEntry(alias: String) = alias in keys
            override fun engineIsCertificateEntry(alias: String) = false
            override fun engineGetCertificate(alias: String): Certificate? = null
            override fun engineGetCertificateChain(alias: String): Array<Certificate>? = null
            override fun engineGetCertificateAlias(certificate: Certificate): String? = null
            override fun engineGetCreationDate(alias: String): Date? = null
            override fun engineSetKeyEntry(alias: String, key: Key, password: CharArray?, chain: Array<Certificate>?) = Unit
            override fun engineSetKeyEntry(alias: String, key: ByteArray, chain: Array<Certificate>?) = Unit
            override fun engineSetCertificateEntry(alias: String, certificate: Certificate) = Unit
            override fun engineStore(stream: OutputStream?, password: CharArray?) = Unit
            override fun engineLoad(stream: InputStream?, password: CharArray?) = Unit
        }

        companion object {
            val keys = mutableMapOf<String, SecretKey>()
            var refusals = 0

            /** Those that will never be read again. */
            val broken = mutableSetOf<String>()
        }
    }
}
