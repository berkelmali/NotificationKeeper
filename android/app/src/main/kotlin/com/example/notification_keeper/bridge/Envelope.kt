package com.example.notification_keeper.bridge

import java.security.GeneralSecurityException
import javax.crypto.Cipher
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * What leaves the phone: a text sealed with AES-256-GCM.
 *
 * It is bound to the pair and to its own id (the "additional data" of GCM), so
 * the server cannot pass one off as another. The two directions have different
 * keys, so it cannot send a phone its own words back either. And it is filled up
 * to a round length: a one-time code would otherwise be told by its size.
 */
object Envelope {
    private const val VERSION = "1"
    private const val TRANSFORMATION = "AES/GCM/NoPadding"
    private const val BLOCK = 256
    private const val TAG_BITS = 128
    private const val IV_BYTES = 12

    fun seal(key: SecretKey, pairId: String, id: String, text: String): String {
        val cipher = Cipher.getInstance(TRANSFORMATION)
        // The cipher picks the IV: a Keystore key takes no other.
        cipher.init(Cipher.ENCRYPT_MODE, key)
        cipher.updateAAD(binding(pairId, id))
        val sealed = cipher.doFinal(fill(text.toByteArray()))
        return "$VERSION.${encode(cipher.iv + sealed)}"
    }

    /** The text, or null for anything that is not from the other phone, for this id, unchanged. */
    fun open(key: SecretKey, pairId: String, id: String, envelope: String): String? {
        if (!envelope.startsWith("$VERSION.")) return null
        return try {
            val bytes = decode(envelope.substring(VERSION.length + 1))
            if (bytes.size <= IV_BYTES) return null
            val cipher = Cipher.getInstance(TRANSFORMATION)
            cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(TAG_BITS, bytes, 0, IV_BYTES))
            cipher.updateAAD(binding(pairId, id))
            empty(cipher.doFinal(bytes, IV_BYTES, bytes.size - IV_BYTES))?.toString(Charsets.UTF_8)
        } catch (e: GeneralSecurityException) {
            null
        } catch (e: IllegalArgumentException) {
            null
        }
    }

    private fun binding(pairId: String, id: String) = "nk-bridge-$VERSION|$pairId|$id".toByteArray()

    /** A one bit marks the end of the text, zeros fill up the rest. */
    private fun fill(text: ByteArray): ByteArray =
        text.copyOf((text.size / BLOCK + 1) * BLOCK).also { it[text.size] = 0x80.toByte() }

    private fun empty(filled: ByteArray): ByteArray? {
        val end = filled.indexOfLast { it != 0.toByte() }
        return if (end < 0 || filled[end] != 0x80.toByte()) null else filled.copyOf(end)
    }

    fun encode(bytes: ByteArray): String = android.util.Base64.encodeToString(bytes, android.util.Base64.NO_WRAP)
    fun decode(text: String): ByteArray = android.util.Base64.decode(text, android.util.Base64.NO_WRAP)
}
