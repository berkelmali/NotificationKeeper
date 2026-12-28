package com.example.notification_keeper.bridge

import org.json.JSONObject

/**
 * How a phone of the pair is: what its owner calls it, whether it sends, shows or
 * both, and its battery. The server only gets to see it sealed.
 */
data class PhoneStatus(
    val name: String = "",
    val sends: Boolean = true,
    val receives: Boolean = true,
    /** In percent; null when not known. */
    val battery: Int? = null,
    val charging: Boolean = false,
    /** When it was so, by the clock of the phone it is about. */
    val at: Long = 0,
) {
    fun toJson(): JSONObject = JSONObject()
        .put("name", name).put("sends", sends).put("receives", receives)
        .put("battery", battery).put("charging", charging).put("at", at)

    companion object {
        /** Under this id a status is sealed; an event's is a UUID. */
        const val ID = "status"
        const val NAME_LENGTH = 40

        fun of(json: JSONObject) = PhoneStatus(
            name = json.optString("name").take(NAME_LENGTH),
            sends = json.optBoolean("sends", true),
            receives = json.optBoolean("receives", true),
            battery = if (json.has("battery")) json.optInt("battery").coerceIn(0, 100) else null,
            charging = json.optBoolean("charging"),
            at = json.optLong("at"),
        )
    }
}
