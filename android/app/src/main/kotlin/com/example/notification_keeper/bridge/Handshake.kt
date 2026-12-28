package com.example.notification_keeper.bridge

import java.math.BigInteger
import java.security.KeyFactory
import java.security.KeyPairGenerator
import java.security.MessageDigest
import java.security.PrivateKey
import java.security.SecureRandom
import java.security.interfaces.ECPublicKey
import java.security.spec.ECFieldFp
import java.security.spec.ECGenParameterSpec
import java.security.spec.X509EncodedKeySpec
import javax.crypto.KeyAgreement
import javax.crypto.Mac
import javax.crypto.spec.SecretKeySpec

/**
 * How two phones come to share keys that the server between them does not know.
 *
 * The six digit code only brings them together. It is no secret to make a key
 * from: the server has seen it, and there are only a million of them. The keys
 * come from an exchange of P-256 public keys (ECDH) instead.
 *
 * What is left is a server that hands each phone a key of its own and reads
 * along in the middle. Against that both screens show a number worked out from
 * everything that was exchanged, and the owner compares them. Six digits are
 * enough only if nobody can try keys until the numbers agree, so:
 *
 *   1. the phone with the code sends a commitment: a hash of its key and nonce;
 *   2. the other phone answers with its key and nonce;
 *   3. only then does the first one show what it committed to.
 *
 * Whoever sits in the middle has to choose their keys before they can know
 * either number, and is found out all but once in a million times.
 */
object Handshake {
    /** The phone that shows the code, and the one it is entered on. */
    enum class Side { OFFER, JOIN }

    /** What a phone shows the other one. */
    class Share(val publicKey: ByteArray, val nonce: ByteArray)

    /** One phone's half of one pairing. The private key is never written down. */
    class Half internal constructor(internal val privateKey: PrivateKey, val share: Share)

    /** The outcome: the [number] to compare, and a key for each direction. */
    class Agreed(val number: String, val sendKey: ByteArray, val receiveKey: ByteArray)

    class Refused(message: String) : Exception(message)

    fun start(): Half {
        val pair = KeyPairGenerator.getInstance("EC").run {
            initialize(ECGenParameterSpec("secp256r1"))
            generateKeyPair()
        }
        return Half(pair.private, Share(pair.public.encoded, ByteArray(32).also { SecureRandom().nextBytes(it) }))
    }

    fun commitment(share: Share): ByteArray = hash("commitment", share.publicKey, share.nonce)

    /**
     * Works out the number and the keys. [commitment] is the one the offering
     * phone sent first; what it shows now has to be what it committed to.
     */
    fun agree(side: Side, mine: Half, theirs: Share, commitment: ByteArray, pairId: String): Agreed {
        val offer = if (side == Side.OFFER) mine.share else theirs
        val join = if (side == Side.OFFER) theirs else mine.share
        if (!MessageDigest.isEqual(commitment(offer), commitment)) throw Refused("Not the key it committed to")

        val shared = KeyAgreement.getInstance("ECDH").run {
            init(mine.privateKey)
            doPhase(publicKey(theirs.publicKey, mine.share.publicKey), true)
            generateSecret()
        }
        val transcript = hash(
            "transcript", pairId.toByteArray(), commitment, offer.publicKey, offer.nonce, join.publicKey, join.nonce
        )
        val secret = extract(transcript, shared)
        val fromOffer = expand(secret, "$VERSION offer to join")
        val fromJoin = expand(secret, "$VERSION join to offer")
        return Agreed(
            number = number(transcript),
            sendKey = if (side == Side.OFFER) fromOffer else fromJoin,
            receiveKey = if (side == Side.OFFER) fromJoin else fromOffer,
        )
    }

    private fun number(transcript: ByteArray): String {
        val first = BigInteger(1, hash("number", transcript).copyOf(8))
        return first.mod(BigInteger.valueOf(1_000_000)).toString().padStart(6, '0')
    }

    /** Reads the other phone's key, and makes sure it is a point on the curve that [ours] is on. */
    private fun publicKey(encoded: ByteArray, ours: ByteArray): ECPublicKey {
        val factory = KeyFactory.getInstance("EC")
        val curve = (factory.generatePublic(X509EncodedKeySpec(ours)) as ECPublicKey).params
        val key = try {
            factory.generatePublic(X509EncodedKeySpec(encoded)) as ECPublicKey
        } catch (e: Exception) {
            throw Refused("Not a public key")
        }
        val p = (curve.curve.field as ECFieldFp).p
        val x = key.w.affineX
        val y = key.w.affineY
        val sameCurve = key.params.curve == curve.curve && key.params.generator == curve.generator && key.params.order == curve.order
        val onCurve = sameCurve && x != null && y != null && x.signum() >= 0 && y.signum() >= 0 && x < p && y < p &&
            y.multiply(y).mod(p) == x.pow(3).add(curve.curve.a.multiply(x)).add(curve.curve.b).mod(p)
        if (!onCurve) throw Refused("Not a point on the curve")
        return key
    }

    // --- HKDF-SHA256 (RFC 5869), which Android has no function for ---

    internal fun extract(salt: ByteArray, secret: ByteArray): ByteArray = hmac(salt, secret)

    /** One block of output: 32 bytes, an AES-256 key. */
    internal fun expand(key: ByteArray, info: String): ByteArray = hmac(key, info.toByteArray() + 1)

    private fun hmac(key: ByteArray, data: ByteArray): ByteArray =
        Mac.getInstance("HmacSHA256").run {
            init(SecretKeySpec(key, "HmacSHA256"))
            doFinal(data)
        }

    /** A hash for one [purpose]. Every part goes in with its length, so none can pass for a piece of the next. */
    private fun hash(purpose: String, vararg parts: ByteArray): ByteArray =
        MessageDigest.getInstance("SHA-256").run {
            for (part in listOf("$VERSION $purpose".toByteArray(), *parts)) {
                update(byteArrayOf((part.size shr 24).toByte(), (part.size shr 16).toByte(), (part.size shr 8).toByte(), part.size.toByte()))
                update(part)
            }
            digest()
        }

    private const val VERSION = "nk-bridge-1"
}
