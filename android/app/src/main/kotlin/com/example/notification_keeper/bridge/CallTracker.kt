package com.example.notification_keeper.bridge

import com.example.notification_keeper.bridge.RemoteEvent.Call.State

/** Tells an incoming call, and how it ended, from what Android says of the phone's state. */
class CallTracker {
    /** [since] is when it began to ring, and what the call is known by. */
    data class Call(val number: String?, val since: Long, val state: State)

    private var ringing: Call? = null

    @Synchronized
    fun rings(number: String?, now: Long): Call? {
        val current = ringing
        if (current != null && (number == null || number == current.number)) return null
        // The number came after the first ring; anything else is another call.
        val since = if (current != null && current.number == null) current.since else now
        return Call(number, since, State.RINGING).also { ringing = it }
    }

    /** Somebody picked up. */
    @Synchronized
    fun answered(): Call? = end(State.ANSWERED)

    /** The line is free again: nobody did, if it was still ringing. */
    @Synchronized
    fun idle(): Call? = end(State.MISSED)

    private fun end(how: State): Call? = ringing?.copy(state = how).also { ringing = null }
}
