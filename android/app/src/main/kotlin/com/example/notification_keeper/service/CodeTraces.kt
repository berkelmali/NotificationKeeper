package com.example.notification_keeper.service

import android.content.Context
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.service.CaptureMemory.Moment
import com.example.notification_keeper.service.CaptureMemory.Said
import com.example.notification_keeper.worker.CodeShredder

/**
 * What [CaptureMemory] still has of a destroyed code: the message's text as a
 * number. With the bullets beside it in the archive, trying every code until the
 * number fits takes a second. So the number becomes that of the text with the
 * bullets, by which the message is known just as well.
 */
object CodeTraces {
    private const val PREF_OLD_CLEARED = "old_code_traces_cleared"

    /** How long after its row a post of the same notification can be from (see NotificationListener.keptRow). */
    private const val POSTED_AGAIN_MS = 30_000L

    /** What a message says once the code in it is destroyed; null when there is none in it. */
    fun wiped(title: String?, text: String?, code: String?): Said? {
        val said = Said(CodeShredder.redactTitle(title, code).hashCode(), CodeShredder.redact(text).hashCode())
        return said.takeIf { it.textHash != text.hashCode() || it.titleHash != title.hashCode() }
    }

    /** Before the codes of [rows] are destroyed: only now is it known what the numbers are of. */
    suspend fun forget(context: Context, rows: List<NotificationEntity>) {
        val byApp = rows.filter { it.sourceDevice == null }.groupBy { it.packageName }
        NotificationListener.reword(context) { key, said ->
            val ours = byApp[appOf(key)].orEmpty()
            val changes = mutableMapOf<Moment, Said>()
            for (moment in said) ours.firstNotNullOfOrNull { wipedAs(it, moment) }?.let { changes[moment] = it }
            changes
        }
    }

    private fun wipedAs(row: NotificationEntity, moment: Moment): Said? {
        if (moment.titleHash != null && moment.titleHash != row.title.hashCode() || !isAt(row, moment)) return null
        val text = (listOf(row.content) + EditHistory.texts(row.earlierText)).firstOrNull { it.hashCode() == moment.textHash }
        return if (text == null) null else wiped(row.title, text, row.extractedCode)
    }

    /** A message that was given no time of its own has none in the memory either. */
    private fun isAt(row: NotificationEntity, moment: Moment): Boolean =
        moment.time <= 0 || moment.time == row.timestamp ||
            !moment.isChat && moment.time - row.timestamp in 0..POSTED_AGAIN_MS

    /**
     * Once: what was left of the codes that were destroyed up to 2.8.4. Their text
     * is gone, so a number has to be the only one at its moment that no row
     * explains, and the row the only one without a number. What the user deleted
     * from the archive since cannot be told, and stays.
     */
    suspend fun forgetOld(context: Context) {
        val prefs = context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE)
        if (prefs.getBoolean(PREF_OLD_CLEARED, false)) return
        val dao = AppDatabase.getDatabase(context).notificationDao()
        val apps = dao.getAppsWithShreddedCodes().toSet()
        if (apps.isNotEmpty()) {
            val moments = mutableSetOf<Triple<String, Long, Boolean>>()
            NotificationListener.reword(context) { key, said ->
                val app = appOf(key)
                if (app in apps) said.mapTo(moments) { Triple(app, it.time, it.isChat) }
                emptyMap()
            }
            val rows = moments.filter { it.second > 0 }.associateWith { (app, time, isChat) ->
                dao.getBetween(app, if (isChat) time else time - POSTED_AGAIN_MS, time)
            }.filterValues { all -> all.any { it.codeShredded } }
            NotificationListener.reword(context) { key, said ->
                val app = appOf(key)
                said.groupBy { Triple(app, it.time, it.isChat) }.flatMap { (at, group) -> unexplained(rows[at].orEmpty(), group) }.toMap()
            }
        }
        prefs.edit().putBoolean(PREF_OLD_CLEARED, true).apply()
    }

    private fun unexplained(rows: List<NotificationEntity>, said: List<Moment>): List<Pair<Moment, Said>> {
        fun explains(row: NotificationEntity, moment: Moment) =
            (listOf(row.content) + EditHistory.texts(row.earlierText)).any { it.hashCode() == moment.textHash }
        val left = said.filter { moment -> rows.none { explains(it, moment) } }
        val wiped = rows.filter { row -> row.codeShredded && said.none { explains(row, it) } }
        return if (left.size != wiped.size) emptyList()
        else left.zip(wiped) { moment, row -> moment to Said(row.title.hashCode(), row.content.hashCode()) }
    }

    /** The app in a notification's key: the phone's user, the app, the number, the tag. */
    private fun appOf(key: String): String = key.split('|').getOrNull(1).orEmpty()
}
