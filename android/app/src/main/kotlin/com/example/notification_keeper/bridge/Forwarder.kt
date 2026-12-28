package com.example.notification_keeper.bridge

import android.Manifest
import android.app.Notification
import android.content.Context
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.ContactsContract
import android.provider.Telephony
import android.telecom.TelecomManager
import android.util.Log
import com.example.notification_keeper.apps.AppCatalog
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.service.CodeExtractor
import com.example.notification_keeper.service.HiddenApps

/** Decides what of this phone goes to the other one, and puts it on its way. */
class Forwarder(private val context: Context, private val store: BridgeStore, private val courier: Courier) {
    private val once = SmsOnce()

    /** What the listener has just kept. True when something is to be sent. */
    suspend fun captured(rows: List<NotificationEntity>, now: Long = System.currentTimeMillis()): Boolean {
        if (!courier.isSending) return false
        val choice = store.choice
        val hidden = HiddenApps.of(context)
        // A listener that is new here finds what was in the shade long before there was another phone.
        val from = maxOf(now - NEWS_MS, store.pair?.since ?: return false)
        var any = false
        for (row in rows) {
            // Never what came from the other phone: it would go back and forth for good.
            if (row.sourceDevice != null || row.isOwn || row.timestamp < from) continue
            val event = when {
                row.packageName == smsApp() -> smsShown(row, choice, now)
                // The phone app's own word on a call that is sent as a call.
                choice.calls && row.packageName == phoneApp() && row.category in CALLS -> null
                choice.allows(row.packageName, row.packageName in hidden) -> RemoteEvent.Note(
                    row.packageName, AppCatalog(context).label(row.packageName), row.title, row.content,
                    row.messagingUser, row.category, row.timestamp,
                )
                else -> null
            } ?: continue
            any = courier.put(event) || any
        }
        return any
    }

    /**
     * An SMS as the SMS app shows it: how it goes when this app may not read SMS,
     * and the only way for a chat message (RCS), which is none.
     */
    private fun smsShown(row: NotificationEntity, choice: Choice, now: Long): RemoteEvent? {
        val text = row.content ?: return null
        if (!wanted(choice, row.title, text) || !once.isNew(text, SmsOnce.Way.SHOWN, now)) return null
        return RemoteEvent.Sms(row.packageName, row.title ?: row.messagingUser.orEmpty(), text, row.timestamp)
    }

    /** An SMS as the phone gets it, before any app shows it: with its code, which Android hides from listeners. */
    suspend fun sms(number: String, text: String, now: Long = System.currentTimeMillis()): Boolean {
        if (!courier.isSending || !wanted(store.choice, number, text)) return false
        if (!once.isNew(text, SmsOnce.Way.RECEIVED, now)) return false
        return courier.put(RemoteEvent.Sms(smsApp() ?: "com.android.mms", nameOf(number) ?: number, text, now))
    }

    private fun wanted(choice: Choice, from: String?, text: String) =
        choice.sms && (!choice.codesOnly || CodeExtractor.extract(from, text) != null)

    suspend fun call(call: CallTracker.Call): Boolean {
        if (!courier.isSending || !store.choice.calls) return false
        val who = call.number?.let { nameOf(it) ?: it }
        return courier.put(RemoteEvent.Call(phoneApp() ?: "com.android.dialer", who, call.state, call.since))
    }

    private fun smsApp(): String? = Telephony.Sms.getDefaultSmsPackage(context)
    private fun phoneApp(): String? = context.getSystemService(TelecomManager::class.java)?.defaultDialerPackage

    /** Who has [number] in this phone's contacts, if the app may look. */
    private fun nameOf(number: String): String? {
        if (context.checkSelfPermission(Manifest.permission.READ_CONTACTS) != PackageManager.PERMISSION_GRANTED) return null
        val lookup = Uri.withAppendedPath(ContactsContract.PhoneLookup.CONTENT_FILTER_URI, Uri.encode(number))
        return try {
            context.contentResolver.query(lookup, arrayOf(ContactsContract.PhoneLookup.DISPLAY_NAME), null, null, null)
                ?.use { if (it.moveToFirst()) it.getString(0)?.ifBlank { null } else null }
        } catch (e: Exception) {
            Log.w("Forwarder", "No contacts: ${e.message}")
            null
        }
    }

    private companion object {
        /** What the listener catches up on after a while without a connection to Android is news for as long as an event lives. */
        const val NEWS_MS = 24 * 60 * 60_000L
        val CALLS = setOf(Notification.CATEGORY_CALL, "missed_call")
    }
}

/**
 * An SMS is seen twice: when the phone gets it, and when the SMS app shows it. In
 * which order is up to the phone. It goes once: as often as either way has seen
 * it, so that two that say the same are still two.
 */
class SmsOnce {
    enum class Way { RECEIVED, SHOWN }

    private class Seen(var at: Long) {
        val times = IntArray(Way.entries.size)
    }

    private val seen = LinkedHashMap<String, Seen>()

    @Synchronized
    fun isNew(text: String, way: Way, now: Long): Boolean {
        seen.values.removeAll { now - it.at > WINDOW_MS }
        val entry = seen.getOrPut(text.filterNot(Char::isWhitespace).take(COMPARED)) { Seen(now) }
        entry.at = now
        val before = entry.times.max()
        return ++entry.times[way.ordinal] > before
    }

    private companion object {
        const val WINDOW_MS = 10 * 60_000L
        const val COMPARED = 200
    }
}
