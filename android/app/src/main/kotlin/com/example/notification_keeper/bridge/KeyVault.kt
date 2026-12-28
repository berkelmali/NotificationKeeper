package com.example.notification_keeper.bridge

import android.os.Looper
import android.os.SystemClock
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.security.keystore.KeyProtection
import android.util.Log
import java.security.KeyStore
import java.util.concurrent.ConcurrentHashMap
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.SecretKeySpec

/**
 * Where the keys of the pair are, and the one that seals what the bridge writes down.
 * Null is a key that is not there. For one that cannot be read at the moment, asking throws [Unreadable].
 */
interface KeyVault {
    /** The keys are there and do not work right now: nothing may be made anew or given up for it. */
    class Unreadable(cause: Throwable? = null) : BridgeServer.Unreachable("The keys cannot be used now: ${cause?.message}", cause)

    fun keep(sendKey: ByteArray, receiveKey: ByteArray)
    val sendKey: SecretKey?
    val receiveKey: SecretKey?

    /** For this phone's own notes; made when it is first asked for. */
    val ownKey: SecretKey

    /** Forgets the pair. */
    fun forget()
}

/**
 * The keys in the Android Keystore. Once in there they can be used but not read,
 * not even by this app, and they are in no backup and move to no other phone.
 *
 * They work with the screen locked: a phone that lies at home is never unlocked.
 *
 * The Keystore is a service of its own that does not always answer. A key is only
 * taken for gone when it could not be read for [GONE_MS]: one that is broken for
 * good would otherwise keep its owner from ever pairing again.
 */
object KeystoreVault : KeyVault {
    private const val TAG = "KeystoreVault"
    private const val KEYSTORE = "AndroidKeyStore"
    private const val SEND = "notification_keeper_bridge_send"
    private const val RECEIVE = "notification_keeper_bridge_receive"
    private const val OWN = "notification_keeper_bridge_own"

    private const val GONE_MS = 60 * 60_000L
    private val SHORT_MS = longArrayOf(50, 100)
    private val LONG_MS = longArrayOf(50, 100, 200, 400, 800)

    private val unreadableSince = ConcurrentHashMap<String, Long>()

    private val store get() = KeyStore.getInstance(KEYSTORE).apply { load(null) }

    override fun keep(sendKey: ByteArray, receiveKey: ByteArray) {
        put(SEND, sendKey, KeyProperties.PURPOSE_ENCRYPT)
        put(RECEIVE, receiveKey, KeyProperties.PURPOSE_DECRYPT)
    }

    private fun put(alias: String, key: ByteArray, purpose: Int) = store.setEntry(
        alias,
        KeyStore.SecretKeyEntry(SecretKeySpec(key, "AES")),
        KeyProtection.Builder(purpose)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .build()
    )

    override val sendKey get() = get(SEND)
    override val receiveKey get() = get(RECEIVE)

    override val ownKey: SecretKey
        @Synchronized get() = get(OWN) ?: KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE).run {
            init(
                KeyGenParameterSpec.Builder(OWN, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                    .setKeySize(256)
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .build()
            )
            generateKey()
        }

    private fun get(alias: String): SecretKey? {
        // The screen must not stand still for it. In the background an SMS may hang on it.
        val pauses = if (Looper.myLooper() == Looper.getMainLooper()) SHORT_MS else LONG_MS
        for (pause in pauses) {
            try {
                return read(alias)
            } catch (e: Exception) {
                Thread.sleep(pause)
            }
        }
        return try {
            read(alias)
        } catch (e: Exception) {
            Log.w(TAG, "A key cannot be read: ${e.message}")
            val now = SystemClock.elapsedRealtime()
            if (now - unreadableSince.getOrPut(alias) { now } < GONE_MS) throw KeyVault.Unreadable(e)
            null
        }
    }

    private fun read(alias: String): SecretKey? =
        (store.getKey(alias, null) as? SecretKey).also { unreadableSince.remove(alias) }

    override fun forget() {
        for (alias in listOf(SEND, RECEIVE)) {
            try {
                store.deleteEntry(alias)
            } catch (e: Exception) {
                Log.w(TAG, "A key was not there to delete: ${e.message}")
            }
        }
    }
}
