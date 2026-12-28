package com.example.notification_keeper.bridge

import android.os.SystemClock
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import javax.net.ssl.HttpsURLConnection
import javax.net.ssl.SSLContext
import javax.net.ssl.SSLSocketFactory

/** The functions of supabase/migrations, called by name. */
interface BridgeServer {
    /** Throws [Unreachable] when trying again later may help, and [Rejected] when it will not. */
    suspend fun call(function: String, arguments: JSONObject = JSONObject()): JSONObject

    /** Has the other phone of the pair told that something waits for it. */
    suspend fun wake() {}

    /** Whether the event [id] is still there: the other phone takes away what it has. */
    suspend fun isWaiting(id: String): Boolean

    /** Not now. What there is stays as it is, and is tried again. */
    open class Unreachable(message: String, cause: Throwable? = null) : IOException(message, cause)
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

    override suspend fun isWaiting(id: String): Boolean =
        answer("/rest/v1/events?select=id&id=eq.$id", null).parsed(::JSONArray).length() > 0

    private suspend fun ask(path: String, arguments: JSONObject): JSONObject = answer(path, arguments).body()

    /** Without [arguments] it only reads. */
    private suspend fun answer(path: String, arguments: JSONObject?): Answer = withContext(Dispatchers.IO) {
        val token = token()
        val answer = send(path, arguments, token)
        // The server's clock decides when a session is over, not this phone's.
        if (answer.code == 401) send(path, arguments, token(refused = token)) else answer
    }

    private suspend fun token(refused: String? = null): String = signingIn.withLock {
        val session = store.session
        if (session != null) {
            val usable = session.access != refused && clock() < session.expiresAt - EARLY_MS
            if (usable) return session.access
            val answer = send("/auth/v1/token?grant_type=refresh_token", JSONObject().put("refresh_token", session.refresh), null)
            // Only a clear no ends a session, and with it the pair. A busy or broken server does not.
            if (answer.code !in GONE) return keep(answer.body())
            store.session = null
        }
        keep(send("/auth/v1/signup", JSONObject().put("data", JSONObject()), null).body())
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
        fun body(): JSONObject = parsed(::JSONObject)

        fun <T> parsed(read: (String) -> T): T = when {
            code in 200..299 -> try {
                read(text)
            } catch (e: JSONException) {
                // The sign-in page of a public Wi-Fi, as a rule.
                throw BridgeServer.Unreachable("Not an answer from the bridge", e)
            }
            code == 429 || code >= 500 -> throw BridgeServer.Unreachable("The server says $code")
            else -> throw BridgeServer.Rejected(code, "The server says $code")
        }
    }

    private var sockets: SSLSocketFactory? = null
    private var usedAt = 0L

    /**
     * Connections are only taken up again by those with the same factory. One that is
     * older may have been cut while the phone slept, without a word: a question on it
     * would wait for its whole timeout, just when somebody turns the screen on for a code.
     */
    @Synchronized
    private fun sockets(): SSLSocketFactory {
        val now = SystemClock.elapsedRealtime()
        val known = sockets.takeIf { now - usedAt < REUSE_MS }
        usedAt = now
        return known ?: SSLContext.getInstance("TLS").apply { init(null, null, null) }.socketFactory.also { sockets = it }
    }

    private fun send(path: String, body: JSONObject?, token: String?): Answer {
        val connection = try {
            URL(url.trimEnd('/') + path).openConnection() as HttpURLConnection
        } catch (e: IOException) {
            throw BridgeServer.Unreachable("Not an address", e)
        }
        return try {
            if (connection is HttpsURLConnection) connection.sslSocketFactory = sockets()
            connection.requestMethod = if (body == null) "GET" else "POST"
            connection.connectTimeout = TIMEOUT_MS
            connection.readTimeout = TIMEOUT_MS
            // The session goes to this server and to no other it may point to.
            connection.instanceFollowRedirects = false
            connection.setRequestProperty("apikey", key)
            if (token != null) connection.setRequestProperty("Authorization", "Bearer $token")
            if (body != null) {
                connection.doOutput = true
                connection.setRequestProperty("Content-Type", "application/json")
                connection.outputStream.use { it.write(body.toString().toByteArray()) }
            }
            val code = connection.responseCode
            val stream = if (code in 200..299) connection.inputStream else connection.errorStream
            // Read to its end, the connection stays open for the next question, which may be seconds away.
            Answer(code, stream?.use { it.readBytes().toString(Charsets.UTF_8) }.orEmpty())
        } catch (e: IOException) {
            connection.disconnect()
            throw BridgeServer.Unreachable("No connection: ${e.message}", e)
        }
    }

    private companion object {
        const val TIMEOUT_MS = 15_000

        /** Longer than it takes to ask again while the screen is on. */
        const val REUSE_MS = 20_000L
        const val EARLY_MS = 60_000L
        // Not 401: that is about the key of the project, and a new user would leave the pair for nothing.
        val GONE = setOf(400, 403, 404)
    }
}
