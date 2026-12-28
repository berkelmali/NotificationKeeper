package com.example.notification_keeper.bridge

import androidx.core.app.NotificationCompat
import com.example.notification_keeper.service.CodeExtractor
import org.json.JSONException
import org.json.JSONObject

/** One thing that happened on a phone, for the other one of the pair. It only travels sealed (see [Envelope]). */
sealed class RemoteEvent {
    /** When it happened, by the clock of the phone it happened on. */
    abstract val at: Long

    /** A notification that was kept there. */
    data class Note(
        val app: String,
        /** What the app is called: the other phone may not have it. */
        val label: String?,
        val title: String?,
        val text: String?,
        val who: String?,
        val category: String?,
        override val at: Long,
    ) : RemoteEvent()

    /** [from] is the contact's name, or the number. */
    data class Sms(val app: String, val from: String, val text: String, override val at: Long) : RemoteEvent()

    /** [who] is the contact's name or the number; null when the phone may not know, or nobody can. */
    data class Call(val app: String, val who: String?, val state: State, override val at: Long) : RemoteEvent() {
        enum class State { RINGING, MISSED, ANSWERED }
    }

    /** That phone is about to go out. */
    data class LowBattery(val percent: Int, override val at: Long) : RemoteEvent()

    /** The owner wants to know whether anything gets through at all. */
    data class Test(override val at: Long) : RemoteEvent()

    /**
     * With the one-time code in it, for a receiver that cannot find it by itself: the
     * page for the iPhone (tools/bridge_iphone). The app looks again, by its own rules.
     */
    fun toJson(): JSONObject = when (this) {
        is Note -> json("note").put("app", app).put("label", label.short()).put("title", title.short())
            .put("text", text?.take(TEXT)).put("who", who.short()).put("category", category.short())
            .put("code", if (category == NotificationCompat.CATEGORY_CALL) null else CodeExtractor.extract(title, text))
        is Sms -> json("sms").put("app", app).put("from", from.short()).put("text", text.take(TEXT))
            .put("code", CodeExtractor.extract(from, text))
        is Call -> json("call").put("app", app).put("who", who.short()).put("state", state.name)
        is LowBattery -> json("battery").put("percent", percent)
        is Test -> json("test")
    }

    /** The same with half its text, for one that is too long for the server. */
    fun shorter(): RemoteEvent = when (this) {
        is Note -> copy(text = text?.half())
        is Sms -> copy(text = text.half())
        else -> this
    }

    private fun json(kind: String) = JSONObject().put("kind", kind).put("at", at)
    private fun String?.short() = this?.take(SHORT)
    private fun String.half() = take(TEXT).let { it.take(it.length / 2) }

    companion object {
        private const val SHORT = 300
        private const val TEXT = 3000

        /** Null for what this version does not know: the other phone may have a newer one. */
        fun of(text: String): RemoteEvent? = try {
            val json = JSONObject(text)
            val at = json.getLong("at")
            when (json.getString("kind")) {
                "note" -> Note(
                    json.getString("app"), json.text("label"), json.text("title"), json.text("text"),
                    json.text("who"), json.text("category"), at,
                )
                "sms" -> Sms(json.getString("app"), json.getString("from"), json.getString("text"), at)
                "call" -> Call(json.getString("app"), json.text("who"), Call.State.valueOf(json.getString("state")), at)
                "battery" -> LowBattery(json.getInt("percent").coerceIn(0, 100), at)
                "test" -> Test(at)
                else -> null
            }
        } catch (e: JSONException) {
            null
        } catch (e: IllegalArgumentException) {
            null
        }

        private fun JSONObject.text(name: String): String? = if (isNull(name)) null else getString(name)
    }
}
