package com.example.notification_keeper.rules

import com.example.notification_keeper.service.KeywordMatcher
import org.json.JSONArray
import org.json.JSONObject

/**
 * What the user wants done with certain notifications. [apps], [words] and the
 * time of day each narrow it down; one that is empty does not.
 */
data class Rule(
    val id: String,
    val name: String,
    val on: Boolean = true,
    val apps: Set<String> = emptySet(),
    /** One of these, as the beginning of a word: "kargo" finds "kargonuz". */
    val words: List<String> = emptyList(),
    /** Minutes of the day; [from] later than [to] goes over midnight. */
    val from: Int? = null,
    val to: Int? = null,
    val action: Action,
    val tag: String? = null,
) {
    enum class Action {
        /** Only the tag. */
        TAG,
        STAR,

        /** An alert, in quiet hours as well. */
        ALERT,

        /** Kept, and cleared from the shade at once. */
        SWEEP,

        /** Like SWEEP, and told about in the next digest. */
        DIGEST,

        /** Not kept. */
        DISCARD,
    }

    fun matches(packageName: String, text: String, minute: Int): Boolean {
        val timed = from != null && to != null
        // One that says nothing about when it applies does not apply to everything.
        if (!on || apps.isEmpty() && words.isEmpty() && !timed) return false
        if (apps.isNotEmpty() && packageName !in apps) return false
        if (timed && !isWithin(minute, from!!, to!!)) return false
        return words.isEmpty() || KeywordMatcher.matchesStart(text, words)
    }

    companion object {
        fun isWithin(minute: Int, from: Int, to: Int): Boolean =
            if (from <= to) minute in from until to else minute >= from || minute < to

        fun decode(json: String?): List<Rule> {
            if (json.isNullOrBlank()) return emptyList()
            return try {
                val all = JSONArray(json)
                (0 until all.length()).mapNotNull { decode(all.getJSONObject(it)) }
            } catch (e: Exception) {
                emptyList()
            }
        }

        private fun decode(rule: JSONObject): Rule? {
            // Written by a newer version of the app: better not applied than wrong.
            val action = Action.entries.firstOrNull { it.name.equals(rule.optString("action"), ignoreCase = true) }
                ?: return null
            fun strings(key: String) = rule.optJSONArray(key)?.let { list -> (0 until list.length()).map(list::getString) }.orEmpty()
            fun minutes(key: String) = if (rule.isNull(key)) null else rule.getInt(key)
            return Rule(
                id = rule.getString("id"), name = rule.optString("name"), on = rule.optBoolean("on", true),
                apps = strings("apps").toSet(), words = strings("words").filter { it.isNotBlank() },
                from = minutes("from"), to = minutes("to"), action = action,
                tag = if (rule.isNull("tag")) null else rule.getString("tag").trim().ifEmpty { null },
            )
        }
    }
}

/** What the rules that match a notification add up to. */
class Verdict(private val rules: List<Rule>) {
    private fun has(action: Rule.Action) = rules.any { it.action == action }

    val alert get() = has(Rule.Action.ALERT)
    val star get() = has(Rule.Action.STAR)

    /** What somebody wants to be told about is never put out of sight by another rule. */
    val discard get() = has(Rule.Action.DISCARD) && !alert && !star
    val digest get() = has(Rule.Action.DIGEST) && !alert && !discard
    val sweep get() = (has(Rule.Action.SWEEP) || digest) && !alert && !discard

    /** Comma-separated, as the archive has them. */
    val tags get() = rules.mapNotNull { it.tag?.replace(",", " ") }.distinct().joinToString(",").ifEmpty { null }

    companion object {
        val NONE = Verdict(emptyList())

        fun of(rules: List<Rule>, packageName: String, text: String, minute: Int): Verdict =
            rules.filter { it.matches(packageName, text, minute) }.let { if (it.isEmpty()) NONE else Verdict(it) }
    }
}
