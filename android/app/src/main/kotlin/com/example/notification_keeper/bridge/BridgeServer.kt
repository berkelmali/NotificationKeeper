package com.example.notification_keeper.bridge

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import org.json.JSONException
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/** The functions of supabase/migrations, called by name. */
interface BridgeServer {
    /** Throws [Unreachable] when trying again later may help, and [Rejected] when it will not. */
    suspend fun call(function: String, arguments: JSONObject = JSONObject()): JSONObject

    /** Has the other phone of the pair told that something waits for it. */
    suspend fun wake() {}

    class Unreachable(message: String, cause: Throwable? = null) : IOException(message, cause)
    class Rejected(val code: Int, message: String) : IOException(message)
}

/**
 * The owner's Supabase project, over its REST API. Signing in is anonymous: a user
 * without a name, an address or a password, made the first time it is needed.
 */
class SupabaseServer(
    private val url: String,
    private val key: String,
    private val store: BridgeStore,
    private val clock: () -> Long = System::currentTimeMillis,
) : BridgeServer {
    // One at a time: a session can be renewed only once.
    private val signingIn = Mutex()

    override suspend fun call(function: String, arguments: JSONObject): JSONObject = ask("/rest/v1/rpc/$function", arguments)

    override suspend fun wake() {
        ask("/functions/v1/wake", JSONObject())
    }

    private suspend fun ask(path: String, arguments: JSONObject): JSONObject = withContext(Dispatchers.IO) {
        val token = token()
        val answer = post(path, arguments, token)
        // The server's clock decides when a session is over, not this phone's.
        if (answer.code == 401) post(path, arguments, token(refused = token)).body() else answer.body()
    }

    private suspend fun token(refused: String? = null): String = signingIn.withLock {
        val session = store.session
        if (session != null) {
            val usable = session.access != refused && clock() < session.expiresAt - EARLY_MS
            if (usable) return session.access
            val answer = post("/auth/v1/token?grant_type=refresh_token", JSONObject().put("refresh_token", session.refresh), null)
            // Only a clear no ends a session, and with it the pair. A busy or broken server does not.
            if (answer.code !in GONE) return keep(answer.body())
            store.session = null
        }
        keep(post("/auth/v1/signup", JSONObject().put("data", JSONObject()), null).body())
    }

    private fun keep(answer: JSONObject): String = try {
        val session = BridgeStore.Session(
            access = answer.getString("access_token"),
            refresh = answer.getString("refresh_token"),
            expiresAt = clock() + answer.getLong("expires_in") * 1000,
        )
        store.session = session
        session.access
    } catch (e: JSONException) {
        throw BridgeServer.Unreachable("Not an answer to signing in", e)
    }

    private class Answer(val code: Int, private val text: String) {
        fun body(): JSONObject = when {
            code in 200..299 -> try {
                JSONObject(text)
            } catch (e: JSONException) {
                // The sign-in page of a public Wi-Fi, as a rule.
                throw BridgeServer.Unreachable("Not an answer from the bridge", e)
            }
            code == 429 || code >= 500 -> throw BridgeServer.Unreachable("The server says $code")
            else -> throw BridgeServer.Rejected(code, "The server says $code")
        }
    }

    private fun post(path: String, body: JSONObject, token: String?): Answer {
        val connection = try {
            URL(url.trimEnd('/') + path).openConnection() as HttpURLConnection
        } catch (e: IOException) {
            throw BridgeServer.Unreachable("Not an address", e)
        }
        return try {
            connection.requestMethod = "POST"
            connection.connectTimeout = TIMEOUT_MS
            connection.readTimeout = TIMEOUT_MS
            // The session goes to this server and to no other it may point to.
            connection.instanceFollowRedirects = false
            connection.doOutput = true
            connection.setRequestProperty("Content-Type", "application/json")
            connection.setRequestProperty("apikey", key)
            if (token != null) connection.setRequestProperty("Authorization", "Bearer $token")
            connection.outputStream.use { it.write(body.toString().toByteArray()) }
            val code = connection.responseCode
            val stream = if (code in 200..299) connection.inputStream else connection.errorStream
            Answer(code, stream?.use { it.readBytes().toString(Charsets.UTF_8) }.orEmpty())
        } catch (e: IOException) {
            throw BridgeServer.Unreachable("No connection: ${e.message}", e)
        } finally {
            connection.disconnect()
        }
    }

    private companion object {
        const val TIMEOUT_MS = 15_000
        const val EARLY_MS = 60_000L
        val GONE = setOf(400, 401, 403, 404)
    }
}
