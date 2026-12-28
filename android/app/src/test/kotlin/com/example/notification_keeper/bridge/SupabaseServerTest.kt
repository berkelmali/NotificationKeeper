package com.example.notification_keeper.bridge

import kotlinx.coroutines.runBlocking
import org.json.JSONObject
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import java.net.InetAddress
import java.net.ServerSocket
import kotlin.concurrent.thread

/** Signing in, staying signed in, and telling "not now" from "no". */
@RunWith(RobolectricTestRunner::class)
class SupabaseServerTest {
    @Test
    fun `whether something still waits is only read`() {
        var there = """[{"id":"x"}]"""
        answer = { if (it.path.startsWith("/auth/")) session(++signIns) else 200 to there }
        assertTrue(runBlocking { phone.server.isWaiting("x") })
        there = "[]"
        assertFalse(runBlocking { phone.server.isWaiting("x") })
        assertEquals("/rest/v1/events?select=id&id=eq.x", requests.last().path)
        assertEquals("", requests.last().body)
    }

    private class Request(val path: String, val headers: Map<String, String>, val body: String)

    private val socket = ServerSocket(0, 50, InetAddress.getLoopbackAddress())
    private val requests = mutableListOf<Request>()
    private var answer: (Request) -> Pair<Int, String> = { 200 to "{}" }
    private var signIns = 0

    init {
        thread(isDaemon = true) {
            while (!socket.isClosed) {
                val client = runCatching { socket.accept() }.getOrNull() ?: break
                client.use {
                    val input = it.getInputStream()
                    fun line() = buildString {
                        while (true) {
                            val c = input.read()
                            if (c < 0 || c == '\n'.code) break
                            if (c != '\r'.code) append(c.toChar())
                        }
                    }
                    val path = line().split(" ").getOrNull(1) ?: return@use
                    val headers = generateSequence { line().ifEmpty { null } }
                        .associate { h -> h.substringBefore(":").lowercase() to h.substringAfter(":").trim() }
                    val body = ByteArray(headers["content-length"]?.toInt() ?: 0)
                    var read = 0
                    while (read < body.size) read += input.read(body, read, body.size - read)
                    val request = Request(path, headers, String(body))
                    requests += request
                    val (code, text) = answer(request)
                    val bytes = text.toByteArray()
                    it.getOutputStream().run {
                        write("HTTP/1.1 $code X\r\nContent-Length: ${bytes.size}\r\nConnection: close\r\nLocation: http://elsewhere.invalid/\r\n\r\n".toByteArray())
                        write(bytes)
                        flush()
                    }
                }
            }
        }
    }

    private var now = 1_000_000L
    private val phone = Phone("phone") { SupabaseServer("http://localhost:${socket.localPort}/", "public-key", it) { now } }

    @After
    fun stop() = socket.close()

    private fun session(n: Int) = 200 to """{"access_token":"access$n","refresh_token":"refresh$n","expires_in":3600}"""

    /** A server that signs in, and takes only the latest session. */
    private fun working(request: Request): Pair<Int, String> = when {
        request.path.startsWith("/auth/") -> session(++signIns)
        request.headers["authorization"] == "Bearer access$signIns" -> 200 to """{"status":"none"}"""
        else -> 401 to "{}"
    }

    private fun call() = runBlocking { phone.server.call("pairing_state") }

    @Test
    fun `it signs in once, without saying who it is`() {
        answer = ::working
        assertEquals("none", call().getString("status"))
        call()
        assertEquals(listOf("/auth/v1/signup", "/rest/v1/rpc/pairing_state", "/rest/v1/rpc/pairing_state"), requests.map { it.path })
        assertEquals("""{"data":{}}""", requests[0].body)
        assertTrue(requests.all { it.headers["apikey"] == "public-key" })
        assertFalse(requests.any { it.path.contains("access") })
        val written = phone.context.getSharedPreferences("notification_keeper_bridge", 0).all.toString()
        assertFalse("the session is sealed", written.contains("access1") || written.contains("refresh1"))
    }

    @Test
    fun `a session is renewed before it runs out, or when the server says so`() {
        answer = ::working
        call()
        now += 3_590_000
        call()
        assertEquals("/auth/v1/token?grant_type=refresh_token", requests[2].path)
        assertEquals("refresh1", JSONObject(requests[2].body).getString("refresh_token"))
        signIns++ // The server no longer takes access2.
        call()
        assertEquals("refresh2", JSONObject(requests.last { it.path.contains("token") }.body).getString("refresh_token"))
    }

    @Test
    fun `only a clear no ends a session`() {
        answer = ::working
        call()
        now += 3_600_000
        for (code in listOf(500, 503, 429)) {
            answer = { code to "{}" }
            assertThrows(BridgeServer.Unreachable::class.java) { call() }
            assertEquals("refresh1", phone.store.session?.refresh)
        }
        answer = { 400 to "{}" }
        assertThrows(BridgeServer.Rejected::class.java) { call() }
        assertNull(phone.store.session)
    }

    @Test
    fun `a key the server does not take is no word on the session`() {
        answer = ::working
        call()
        now += 3_600_000
        answer = { 401 to "{\"message\":\"Invalid API key\"}" }
        assertThrows(BridgeServer.Rejected::class.java) { call() }
        assertEquals("refresh1", phone.store.session?.refresh)
    }

    @Test
    fun `a session that cannot be read for now is not replaced by a new one`() {
        answer = ::working
        call()
        phone.vault.isStuck = true
        runCatching { call() }
        phone.vault.isStuck = false
        assertEquals("a new user would not belong to the pair", 1, requests.count { it.path == "/auth/v1/signup" })
        assertEquals("access1", phone.store.session?.access)
    }

    @Test
    fun `no connection, a hotel's sign-in page and a redirect are all for later`() {
        answer = { 200 to "<html>Welcome</html>" }
        assertThrows(BridgeServer.Unreachable::class.java) { call() }
        answer = ::working
        call()
        answer = { 200 to "<html>Welcome</html>" }
        assertThrows(BridgeServer.Unreachable::class.java) { call() }
        socket.close()
        assertThrows(BridgeServer.Unreachable::class.java) { call() }
        assertEquals("access1", phone.store.session?.access)
    }

    @Test
    fun `waking the other phone is asked of the function, with the same session`() {
        answer = ::working
        assertThrows(BridgeServer.Rejected::class.java) {
            answer = { if (it.path.startsWith("/functions/")) 404 to "{}" else working(it) }
            runBlocking { phone.server.wake() }
        }
        answer = ::working
        runBlocking { phone.server.wake() }
        assertEquals("/functions/v1/wake", requests.last().path)
        assertEquals("Bearer access$signIns", requests.last().headers["authorization"])
    }

    @Test
    fun `the session does not follow a redirect`() {
        answer = ::working
        call()
        answer = { 302 to "" }
        assertThrows(java.io.IOException::class.java) { call() }
        assertEquals(3, requests.size)
    }
}
