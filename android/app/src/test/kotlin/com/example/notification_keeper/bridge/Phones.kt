package com.example.notification_keeper.bridge

import android.content.Context
import android.content.ContextWrapper
import org.robolectric.RuntimeEnvironment
import java.security.SecureRandom
import javax.crypto.SecretKey
import javax.crypto.spec.SecretKeySpec

/** Keys in memory: there is no Android Keystore on a computer. */
class MemoryVault : KeyVault {
    override var sendKey: SecretKey? = null
    override var receiveKey: SecretKey? = null
    override var ownKey: SecretKey = key(ByteArray(32).also { SecureRandom().nextBytes(it) })

    override fun keep(sendKey: ByteArray, receiveKey: ByteArray) {
        this.sendKey = key(sendKey)
        this.receiveKey = key(receiveKey)
    }

    override fun forget() {
        sendKey = null
        receiveKey = null
    }

    companion object {
        fun key(bytes: ByteArray): SecretKey = SecretKeySpec(bytes, "AES")
    }
}

/** A phone of its own, with its own settings, on the computer the tests run on. */
class Phone(private val called: String, server: (BridgeStore) -> BridgeServer) {
    val context: Context = object : ContextWrapper(RuntimeEnvironment.getApplication()) {
        override fun getApplicationContext(): Context = this
        override fun getSharedPreferences(name: String, mode: Int) = super.getSharedPreferences("$called.$name", mode)
    }
    val vault = MemoryVault()
    val store = BridgeStore(context, vault)
    val server = server(store)
    var now = System.currentTimeMillis()
    var pairing = Pairing(this.server, store, vault) { now }

    /** The app is closed and opened again: only what was written down is left. */
    fun restart() {
        pairing = Pairing(server, store, vault) { now }
    }
}
