package com.example.notification_keeper.service

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/**
 * Live updates: tells the Flutter UI that the archive changed.
 *
 * The archive used to be read once when a screen opened and never again, so a
 * notification that arrived while the app was open - or while it sat in the
 * background - stayed invisible until a cold start. The listener service runs
 * in the same process as the activity, so a process-wide sink is enough: when
 * the UI is listening, every change is forwarded; when it is not, events are
 * simply dropped (the UI reloads when it comes back anyway).
 */
object NotificationEvents {
    const val CHANNEL = "com.example.notification_keeper/events"

    // A tiny event vocabulary, so the UI can decide what to reload.
    const val POSTED = "posted"
    const val UPDATED = "updated"
    const val RECALLED = "recalled"

    /** The listener was bound or dropped: the app re-reads whether it is. */
    const val LISTENER = "listener"

    private val main = Handler(Looper.getMainLooper())

    @Volatile
    private var sink: EventChannel.EventSink? = null

    val streamHandler = object : EventChannel.StreamHandler {
        override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
            sink = events
        }

        override fun onCancel(arguments: Any?) {
            sink = null
        }
    }

    /**
     * Safe from any thread; EventSink must be used on the main thread.
     *
     * [rows] are the ids of what changed, or is gone: the app then reads those and
     * not the whole archive, which can be tens of thousands of rows. Null when
     * they cannot be named. A row that changed and is in no event stays as it was
     * on the screen until the app is opened again.
     */
    fun emit(event: String, rows: Collection<Long>? = null) {
        if (sink == null) return
        val message = mapOf("event" to event, "ids" to rows?.toList())
        main.post { sink?.success(message) }
    }
}
