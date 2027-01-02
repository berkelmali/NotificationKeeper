package com.example.notification_keeper.app

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.util.Log
import androidx.activity.result.contract.ActivityResultContracts
import com.example.notification_keeper.backup.AutoBackup
import com.example.notification_keeper.backup.BackupWriter
import com.example.notification_keeper.backup.MediaBackup
import com.example.notification_keeper.data.AppChoices
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.media.DownloadedMedia
import com.example.notification_keeper.media.KeptFileProvider
import com.example.notification_keeper.media.KeptFiles
import com.example.notification_keeper.rules.Planner
import com.example.notification_keeper.service.CaptureLog
import com.example.notification_keeper.service.HiddenApps
import com.example.notification_keeper.service.ListenerHealth
import com.example.notification_keeper.service.NotificationListener
import com.example.notification_keeper.service.SelfTest
import com.example.notification_keeper.widget.NotificationWidgetProvider
import com.example.notification_keeper.worker.ClipboardClearWorker
import com.example.notification_keeper.worker.CodeShredder
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File

/**
 * What the app asks of Android beyond the archive itself: the folders chat apps
 * download to, playing and opening what is kept, rules and reminders.
 */
class ToolsChannel(private val activity: MainActivity, private val scope: CoroutineScope) : MethodChannel.MethodCallHandler {
    /** To tell the app something it did not ask for: a sound came to its end. */
    var channel: MethodChannel? = null

    /** Where in the app a notification or a shortcut leads, until the app goes there. */
    var openPlace: String? = null

    private val context: Context get() = activity.applicationContext
    private val prefs get() = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    private val dao get() = AppDatabase.getDatabase(context).notificationDao()
    private val appPreferences get() = AppDatabase.getDatabase(context).appPreferenceDao()

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            // --- What chat apps download ---
            "mediaFolders" -> answer(result) {
                DownloadedMedia.folders(context).keys.associateWith { DownloadedMedia.isReadable(context, it) }
            }
            "linkMediaFolder" -> {
                val packageName = call.argument<String>("packageName")!!
                pickFolder(DownloadedMedia.pickIntent(packageName), result) { tree ->
                    DownloadedMedia.link(context, packageName, tree)
                    // What came in the last day may still be there.
                    DownloadedMedia.take(context, packageName)
                    true
                }
            }
            "unlinkMediaFolder" -> answer(result) {
                DownloadedMedia.unlink(context, call.argument<String>("packageName")!!)
                true
            }
            "findMedia" -> answer(result) {
                dao.getById(call.argument<Number>("id")!!.toLong())?.let { row ->
                    val search = DownloadedMedia.search(context, row)
                    mapOf(
                        "state" to search.state,
                        "folder" to search.folder,
                        "files" to search.files.map { mapOf("id" to it.id, "name" to it.name, "at" to it.modified) },
                    )
                }
            }
            "mediaPreview" -> answer(result) {
                DownloadedMedia.preview(context, call.argument<String>("packageName")!!, call.argument<String>("file")!!)
            }
            "chooseMedia" -> answer(result) {
                dao.getById(call.argument<Number>("id")!!.toLong())?.let {
                    DownloadedMedia.choose(context, it, call.argument<String>("file")!!, call.argument<String>("name")!!)
                }
            }
            "pickMedia" -> scope.launch {
                val row = withContext(Dispatchers.IO) { dao.getById(call.argument<Number>("id")!!.toLong()) }
                if (row == null) result.success(false)
                else pickFolder(DownloadedMedia.pickFileIntent(row), result) { DownloadedMedia.choose(context, row, it) }
            }
            "mediaLimit" -> result.success(prefs.getInt(KeptFiles.PREF_LIMIT_MB, 0))
            "setMediaLimit" -> answer(result) {
                prefs.edit().putInt(KeptFiles.PREF_LIMIT_MB, call.argument<Int>("megabytes") ?: 0).apply()
                KeptFiles.makeRoom(context)
            }
            // Only the photo or the file goes, the message stays.
            "deleteFiles" -> answer(result) {
                val ids = call.argument<List<Number>>("ids").orEmpty().map { it.toLong() }
                dao.getByIds(ids).forEach(KeptFiles::delete)
                dao.clearFiles(ids)
                true
            }
            // Everything kept from one app, with its photos and files.
            "deleteFrom" -> answer(result) {
                val packageName = call.argument<String>("packageName")!!
                dao.getFilesFrom(packageName).forEach(KeptFiles::delete)
                dao.deleteFrom(packageName)
                AppDatabase.emptyLog(context)
                NotificationWidgetProvider.requestUpdate(context)
                true
            }
            "openFile" -> result.success(
                KeptFileProvider.open(activity, call.argument<String>("path")!!, call.argument<String>("type"))
            )
            "saveFile" -> answer(result) {
                KeptFileProvider.saveCopy(
                    context, call.argument<String>("path")!!, call.argument<String>("type")!!, call.argument<String>("name")
                )
            }
            // --- Rules, digests, reminders ---
            "rules" -> result.success(prefs.getString(Planner.PREF_RULES, null))
            "setRules" -> answer(result) {
                prefs.edit().putString(Planner.PREF_RULES, call.argument<String>("rules")).commit()
                Planner.run(context)
            }
            "digestTimes" -> result.success(Planner.digestTimes(context))
            "setDigestTimes" -> answer(result) {
                val times = call.argument<List<Int>>("times").orEmpty()
                prefs.edit().putString(Planner.PREF_DIGEST_TIMES, times.joinToString(",")).commit()
                Planner.run(context)
            }
            "setReminder" -> answer(result) {
                dao.setReminder(call.argument<Number>("id")!!.toLong(), call.argument<Number>("at")?.toLong())
                Planner.run(context)
            }
            "captureLog" -> result.success(
                CaptureLog.entries().map { mapOf("at" to it.at, "packageName" to it.packageName, "outcome" to it.outcome.name) }
            )
            "listenerWeek" -> answer(result) {
                val connected = NotificationListener.connected
                val week = ListenerHealth.week(context, connected)
                mapOf(
                    "connected" to connected, "from" to week.from, "upFor" to week.upFor,
                    "gaps" to week.gaps.map { listOf(it.first, it.last) },
                )
            }
            "selfTest" -> answer(result) { SelfTest.run(context).let { mapOf("outcome" to it.outcome.name, "tookMs" to it.tookMs) } }
            // --- Codes, answers, colours ---
            "shredAllCodes" -> answer(result) {
                val shown = call.argument<Boolean>("withHidden") == true
                CodeShredder.shredAll(context, except = if (shown) emptySet() else HiddenApps.of(context))
                NotificationWidgetProvider.requestUpdate(context)
            }
            "clearClipboard" -> result.success(prefs.getBoolean(ClipboardClearWorker.PREF, false))
            "setClearClipboard" -> {
                prefs.edit().putBoolean(ClipboardClearWorker.PREF, call.argument<Boolean>("on") == true).apply()
                result.success(true)
            }
            "canReply" -> answer(result) {
                dao.getByIds(listOf(call.argument<Number>("id")!!.toLong())).firstOrNull()
                    ?.let(NotificationListener::canReply) ?: false
            }
            "reply" -> answer(result) {
                dao.getByIds(listOf(call.argument<Number>("id")!!.toLong())).firstOrNull()
                    ?.let { NotificationListener.reply(context, it, call.argument<String>("text")!!) } ?: false
            }
            // --- Behind the PIN ---
            "hiddenApps" -> result.success(HiddenApps.of(context).toList())
            "setHiddenApps" -> answer(result) {
                HiddenApps.set(context, call.argument<List<String>>("packages").orEmpty())
                NotificationWidgetProvider.requestUpdate(context)
            }
            // --- The automatic backup ---
            "autoBackup" -> answer(result) { AutoBackup.state(context) }
            "startAutoBackup" -> {
                val password = call.argument<String>("password")!!
                val days = call.argument<Int>("days")!!
                pickFolder(AutoBackup.pickIntent(), result) {
                    // Whatever goes wrong here is a folder that did not do, not one that was not picked.
                    runCatching { AutoBackup.turnOn(context, it, password, days) }.getOrDefault(false)
                }
            }
            "setAutoBackupDays" -> answer(result) { AutoBackup.setDays(context, call.argument<Int>("days")!!) }
            "backUpNow" -> answer(result) { AutoBackup.run(context) }
            "setAutoBackupFiles" -> answer(result) { AutoBackup.setFiles(context, call.argument<Boolean>("on") == true) }
            "stopAutoBackup" -> answer(result) { AutoBackup.turnOff(context) }
            // --- Photos and files in a backup (see MediaBackup) ---
            "writeBackup" -> answer(result) { writeBackup(call.argument<String>("password")) }
            "restoreFiles" -> answer(result) {
                val done = MediaBackup.restore(
                    context, File(call.argument<String>("path")!!), call.argument<String>("password"), call.argument<LongArray>("rows")!!
                )
                mapOf("added" to done.added, "known" to done.known)
            }
            // --- One app alone ---
            "appChoices" -> answer(result) { AppChoices.of(context) }
            "setTitleOnly" -> answer(result) {
                appPreferences.setTitleOnly(call.argument<String>("packageName")!!, call.argument<Boolean>("on") == true)
            }
            "setAppRetention" -> answer(result) {
                appPreferences.setRetention(call.argument<String>("packageName")!!, call.argument<Int>("days"))
            }
            // --- Screenshots ---
            "blockScreenshots" -> result.success(ScreenGuard.isOn(context))
            "setBlockScreenshots" -> {
                ScreenGuard.set(activity, call.argument<Boolean>("on") == true)
                result.success(true)
            }
            // --- Links in a text ---
            "openLink" -> result.success(openLink(call.argument<String>("uri")!!))
            // The colour Android 12 and later take from the wallpaper.
            "systemColor" -> result.success(
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) context.getColor(android.R.color.system_accent1_500) else null
            )
            "takeOpenPlace" -> {
                result.success(openPlace)
                openPlace = null
            }

            "play" -> result.success(play(call.argument<String>("path")!!))
            "stopPlaying" -> {
                stopPlaying()
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    /**
     * Writes a backup with its photos and files where it can be shared from, and
     * returns its path; null when the phone has no room for it. The app that
     * shares it makes a copy, hence twice.
     */
    private suspend fun writeBackup(password: String?): String? {
        if (context.cacheDir.usableSpace < 2 * KeptFiles.stats(context).second + SPARE_BYTES) return null
        val file = File(context.cacheDir, "notification_keeper_backup_${System.currentTimeMillis()}.nkbackup")
        try {
            val keys = password?.ifEmpty { null }?.let { BackupWriter.deriveKeys(it) }
            file.outputStream().buffered().use { BackupWriter.write(context, keys, it, withFiles = true) }
        } catch (e: Exception) {
            file.delete()
            throw e
        }
        return file.path
    }

    /** Runs [work] off the main thread and answers with what it returns. */
    private fun answer(result: MethodChannel.Result, work: suspend () -> Any?) {
        scope.launch(Dispatchers.IO) {
            try {
                val value = work().let { if (it == Unit) true else it }
                withContext(Dispatchers.Main) { result.success(value) }
            } catch (e: Exception) {
                Log.w(TAG, "Not done", e)
                withContext(Dispatchers.Main) { result.error("FAILED", e.message, null) }
            }
        }
    }

    // --- Android's folder picker ---

    private var picking: Pair<suspend (Uri) -> Any?, MethodChannel.Result>? = null

    private val picker = activity.registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { picked ->
        val (use, result) = picking ?: return@registerForActivityResult
        picking = null
        val tree = picked.data?.data?.takeIf { picked.resultCode == Activity.RESULT_OK }
        // Null is for no folder; false for one that did not do.
        if (tree == null) result.success(null) else answer(result) { use(tree) }
    }

    /** Lets the user pick a folder, and answers with what [use] makes of it. */
    private fun pickFolder(intent: Intent, result: MethodChannel.Result, use: suspend (Uri) -> Any?) {
        picking?.second?.success(null)
        picking = use to result
        try {
            picker.launch(intent)
        } catch (e: Exception) {
            picking = null
            result.success(null)
        }
    }

    /** Shows a page, starts a mail, or fills in a number to call. The user does the rest there. */
    private fun openLink(link: String): Boolean {
        val uri = Uri.parse(link)
        val action = when (uri.scheme) {
            "http", "https" -> Intent.ACTION_VIEW
            "mailto" -> Intent.ACTION_SENDTO
            "tel" -> Intent.ACTION_DIAL
            else -> return false
        }
        return try {
            activity.startActivity(Intent(action, uri))
            true
        } catch (e: Exception) {
            false
        }
    }

    // --- Voice messages ---

    private var player: MediaPlayer? = null

    /** Plays [path], one sound at a time. Returns how long it is in ms, or null when it cannot be played. */
    private fun play(path: String): Int? {
        stopPlaying()
        return try {
            MediaPlayer().run {
                player = this
                setDataSource(path)
                setOnCompletionListener {
                    stopPlaying()
                    channel?.invokeMethod("played", path)
                }
                prepare()
                start()
                duration
            }
        } catch (e: Exception) {
            Log.w(TAG, "Could not play: ${e.message}")
            stopPlaying()
            null
        }
    }

    fun stopPlaying() {
        player?.release()
        player = null
    }

    companion object {
        const val NAME = "com.example.notification_keeper/tools"
        private const val TAG = "ToolsChannel"
        private const val PREFS = "notification_keeper_prefs"
        private const val SPARE_BYTES = 100L * 1024 * 1024
    }
}
