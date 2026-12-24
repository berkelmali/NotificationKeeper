package com.example.notification_keeper.bridge

import android.content.Context
import com.example.notification_keeper.app.BuildConfig

/** The Device Bridge of this phone: one for the whole app, or none in a build without a server. */
class Bridge(server: BridgeServer, val store: BridgeStore, vault: KeyVault) {
    val pairing = Pairing(server, store, vault)

    companion object {
        /** Only https: a session must not go over the air for anybody to read. */
        val isAvailable: Boolean
            get() = BuildConfig.BRIDGE_KEY.isNotEmpty() &&
                (BuildConfig.BRIDGE_URL.startsWith("https://") || BuildConfig.DEBUG && BuildConfig.BRIDGE_URL.isNotEmpty())

        @Volatile
        private var instance: Bridge? = null

        fun of(context: Context): Bridge? {
            if (!isAvailable) return null
            return instance ?: synchronized(this) {
                instance ?: create(context.applicationContext).also { instance = it }
            }
        }

        private fun create(context: Context): Bridge {
            val store = BridgeStore(context, KeystoreVault)
            return Bridge(SupabaseServer(BuildConfig.BRIDGE_URL, BuildConfig.BRIDGE_KEY, store), store, KeystoreVault)
        }
    }
}
