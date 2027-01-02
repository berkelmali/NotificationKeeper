package com.example.notification_keeper.worker

import android.content.Context
import androidx.work.CoroutineWorker
import androidx.work.WorkerParameters
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.service.CodeExtractor
import com.example.notification_keeper.rules.Planner
import com.example.notification_keeper.service.CodeTraces
import com.example.notification_keeper.service.ListenerHealth
import com.example.notification_keeper.service.NotificationEvents
import com.example.notification_keeper.service.NotificationListener
import com.example.notification_keeper.service.ShownAlerts
import com.example.notification_keeper.service.TextFolding
import com.example.notification_keeper.widget.CodeWidgetProvider
import com.example.notification_keeper.widget.NotificationWidgetProvider

/**
 * New feature B: "Code Shredder" — ephemeral verification codes.
 *
 * A one-time password is the single most sensitive thing this app ever stores,
 * and it is worthless roughly a minute after it arrives. Keeping it in the
 * archive forever is all risk and no benefit: anyone who gets past the vault
 * (or reads an unencrypted export) inherits every code the phone ever received.
 *
 * So the user can pick a shred window (off / 5 min / 15 min / 1 hour / 1 day).
 * Once a captured code is older than that window, this pass destroys the digits
 * in place: `extractedCode` is nulled and every code-shaped run in the body (4-8
 * digits, or a 3+3 code split by a space or a dash) is replaced with bullets, and
 * in the title too when the code stands there. The row itself survives, so the
 * archive still records "a verification code arrived from this sender at this
 * time" — the history stays intact, only the secret is gone.
 *
 * Deliberately irreversible: it is an UPDATE over the real row, not a display
 * filter, so the code is gone from the database file, from CSV/JSON exports and
 * from any backup taken afterwards. So is what else there was of it: the alert
 * with the code, the number the message is recognised by ([CodeTraces]), and what
 * SQLite wrote down on the way ([AppDatabase.emptyLog]).
 */
object CodeShredder {
    const val PREF_KEY = "otp_shred_minutes"
    const val WORK_NAME = "CodeShredRoutine"

    // Every shape CodeExtractor accepts as a code: 4-8 digits in a row, and a
    // 3+3 code split by a space or a dash ("482 913", "482-913"). The split
    // shape used to survive the shredder in plain text. Like the extractor, it
    // must stand alone: in a number such as "555-0501" it is not a code.
    private val codeShape = Regex("(?<!\\d)\\d{3}[ -]\\d{3}(?!\\d)|\\d{4,8}")
    private val digit = Regex("\\d")

    // Folded, see TextFolding.
    private val deliveryCode = Regex("(?:teslimat|teslim|delivery) ?(?:kod|sifre|pin|code)")
    private const val DELIVERY_KEPT = 3 * 24 * 60 * 60_000L

    /**
     * What a courier asks for at the door, hours or days after it came. It opens
     * no account, so it is not gone after minutes like a one-time password.
     */
    fun isDeliveryCode(text: String?): Boolean =
        text != null && deliveryCode.containsMatchIn(TextFolding.fold(text))

    /**
     * Replaces the digits of every code-shaped run with bullets, one for one,
     * keeping a split code's space or dash ("482 913" becomes "••• •••").
     */
    fun redact(value: String?): String? =
        value?.replace(codeShape) { match -> match.value.replace(digit, "•") }

    /**
     * The title of a row whose [code] is shredded. It is usually just who sent
     * the message, and that stays: with the digits of the numbers gone, the codes
     * of all of them ended up in one chat called "••••". Only a title with a code
     * in it is wiped.
     */
    fun redactTitle(title: String?, code: String?): String? {
        if (title == null) return null
        val holdsCode = codeShape.findAll(title).any { it.value.filter(Char::isDigit) == code }
        return if (holdsCode || CodeExtractor.extract(null, title) != null) redact(title) else title
    }

    /**
     * Shreds every captured code older than the configured window.
     * Returns how many rows were wiped (0 when the feature is off).
     */
    suspend fun shredExpired(context: Context): Int {
        CodeTraces.forgetOld(context.applicationContext)
        val prefs = context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE)
        // 0 = "keep codes" (shredder disabled)
        val minutes = prefs.getInt(PREF_KEY, 0)
        if (minutes <= 0) return 0

        val now = System.currentTimeMillis()
        return shredBefore(context, now - minutes * 60_000L, keepDeliverySince = now - DELIVERY_KEPT)
    }

    /** Shreds every code there is, whatever its age: the user said so. Not those of [except], which they did not see. */
    suspend fun shredAll(context: Context, except: Set<String> = emptySet()): Int =
        shredBefore(context, Long.MAX_VALUE, except)

    private suspend fun shredBefore(
        context: Context,
        cutoff: Long,
        except: Set<String> = emptySet(),
        keepDeliverySince: Long = Long.MAX_VALUE,
    ): Int {
        val dao = AppDatabase.getDatabase(context.applicationContext).notificationDao()

        val due = dao.getShreddableCodes(cutoff).filter {
            it.packageName !in except && !(it.timestamp >= keepDeliverySince && isDeliveryCode(it.content))
        }
        val shredded = due.map { it.id }
        // First, or after a crash in between nothing would say what to look for.
        if (due.isNotEmpty()) CodeTraces.forget(context.applicationContext, due)
        for (entity in due) {
            dao.shredCode(
                entity.id,
                redactTitle(entity.title, entity.extractedCode),
                redact(entity.content),
                redact(entity.earlierText),
            )
        }
        if (shredded.isNotEmpty()) {
            ShownAlerts.takeBack(context.applicationContext, shredded)
            AppDatabase.emptyLog(context.applicationContext)
            // The home screen widget and an open archive would otherwise keep
            // showing the code until something else refreshed them.
            NotificationWidgetProvider.requestUpdate(context.applicationContext)
            NotificationEvents.emit(NotificationEvents.UPDATED, shredded)
        }
        return shredded.size
    }
}

/**
 * Runs the shred pass on a schedule so codes expire even while the app is
 * closed. 15 minutes is WorkManager's minimum periodic interval; a shorter
 * user-facing window (5 minutes) therefore shreds on the next tick, or
 * immediately the next time the app comes to the front — MainActivity runs the
 * same pass then.
 */
class CodeShredWorker(appContext: Context, workerParams: WorkerParameters) :
    CoroutineWorker(appContext, workerParams) {

    override suspend fun doWork(): Result {
        return try {
            ListenerHealth.note(applicationContext, NotificationListener.connected)
            CodeShredder.shredExpired(applicationContext)
            // What was deleted while somebody was reading.
            AppDatabase.emptyLog(applicationContext)
            CodeWidgetProvider.requestUpdate(applicationContext)
            // A digest or a reminder whose alarm the phone dropped.
            Planner.run(applicationContext)
            Result.success()
        } catch (e: Exception) {
            Result.failure()
        }
    }
}
