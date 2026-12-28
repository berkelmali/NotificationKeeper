package com.example.notification_keeper.bridge

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.security.keystore.KeyProtection
import android.util.Log
import java.security.KeyStore
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.SecretKeySpec

/** Where the keys of the pair are, and the one that seals what the bridge writes down. */
interface KeyVault {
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
 */
object KeystoreVault : KeyVault {
    private const val TAG = "KeystoreVault"
    private const val KEYSTORE = "AndroidKeyStore"
    private const val SEND = "notification_keeper_bridge_send"
    private const val RECEIVE = "notification_keeper_bridge_receive"
    private const val OWN = "notification_keeper_bridge_own"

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

    private fun get(alias: String): SecretKey? = try {
        store.getKey(alias, null) as? SecretKey
    } catch (e: Exception) {
        Log.w(TAG, "A key cannot be read: ${e.message}")
        null
    }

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
