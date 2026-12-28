package com.example.notification_keeper.bridge

import com.example.notification_keeper.bridge.Handshake.Side
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test
import java.security.KeyPairGenerator
import java.security.spec.ECGenParameterSpec

/** Two phones agreeing on keys, and what happens when somebody is in between. */
class HandshakeTest {
    private val home = Handshake.start()
    private val away = Handshake.start()

    @Test
    fun `both phones get the same number, and keys that fit together`() {
        val commitment = Handshake.commitment(home.share)
        val a = Handshake.agree(Side.OFFER, home, away.share, commitment, PAIR)
        val b = Handshake.agree(Side.JOIN, away, home.share, commitment, PAIR)
        assertEquals(a.number, b.number)
        assertTrue(a.number.matches(Regex("\\d{6}")))
        assertArrayEquals(a.sendKey, b.receiveKey)
        assertArrayEquals(a.receiveKey, b.sendKey)
        assertFalse(a.sendKey.contentEquals(a.receiveKey))
        assertEquals(32, a.sendKey.size)
    }

    @Test
    fun `somebody in between shows the phones two different numbers`() {
        val between = Handshake.start()
        val a = Handshake.agree(Side.OFFER, home, between.share, Handshake.commitment(home.share), PAIR)
        val b = Handshake.agree(Side.JOIN, away, between.share, Handshake.commitment(between.share), PAIR)
        assertNotEquals(a.number, b.number)
    }

    @Test
    fun `a key other than the one committed to is refused`() {
        val commitment = Handshake.commitment(home.share)
        val other = Handshake.start().share
        for (shown in listOf(other, Handshake.Share(home.share.publicKey, other.nonce), Handshake.Share(other.publicKey, home.share.nonce))) {
            assertThrows(Handshake.Refused::class.java) { Handshake.agree(Side.JOIN, away, shown, commitment, PAIR) }
        }
    }

    @Test
    fun `the pair is part of the agreement`() {
        val commitment = Handshake.commitment(home.share)
        val one = Handshake.agree(Side.OFFER, home, away.share, commitment, PAIR)
        val two = Handshake.agree(Side.OFFER, home, away.share, commitment, "another")
        assertFalse(one.sendKey.contentEquals(two.sendKey))
    }

    @Test
    fun `what is not a point on the curve is refused`() {
        fun refused(key: ByteArray) {
            val share = Handshake.Share(key, away.share.nonce)
            assertThrows(Handshake.Refused::class.java) {
                Handshake.agree(Side.OFFER, home, share, Handshake.commitment(home.share), PAIR)
            }
        }
        refused(ByteArray(0))
        refused("nonsense".toByteArray())
        // The last byte is the end of Y: now it is a point beside the curve.
        refused(away.share.publicKey.copyOf().also { it[it.size - 1] = (it[it.size - 1].toInt() xor 1).toByte() })
        val otherCurve = KeyPairGenerator.getInstance("EC").run {
            initialize(ECGenParameterSpec("secp384r1"))
            generateKeyPair()
        }
        refused(otherCurve.public.encoded)
    }

    /** RFC 5869, test case 3, whose empty salt is a row of zeros by definition. */
    @Test
    fun `the keys are derived as the standard says`() {
        val prk = Handshake.extract(ByteArray(32), ByteArray(22) { 0x0b })
        assertEquals("19ef24a32c717b167f33a91d6f648bdf96596776afdb6377ac434c1c293ccb04", hex(prk))
        assertEquals("8da4e775a563c18f715f802a063c5a31b8a11f5c5ee1879ec3454e5f3c738d2d", hex(Handshake.expand(prk, "")))
    }

    private fun hex(bytes: ByteArray) = bytes.joinToString("") { "%02x".format(it) }

    private companion object {
        const val PAIR = "7b0f3c1e-0000-4000-8000-000000000001"
    }
}
