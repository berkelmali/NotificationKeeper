package com.example.notification_keeper.media

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.provider.DocumentsContract
import android.util.Log
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.service.NotificationEvents
import com.example.notification_keeper.service.NotificationImageStore
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.File
import java.io.InputStream
import java.util.concurrent.ConcurrentHashMap

/**
 * Keeps what a chat app downloads on its own: the videos, voice messages and
 * documents that are never part of a notification, and the photos that are not
 * yet. "Delete for everyone" deletes them from the chat app's folder as well, so
 * this app takes a copy of its own as soon as they are there.
 *
 * Off until the user picks the chat app's folder. Nothing else of the phone's
 * storage can be read, and no permission is asked for.
 */
object DownloadedMedia {
    private const val TAG = "DownloadedMedia"
    private const val PREFS = "notification_keeper_prefs"
    private const val PREF_FOLDERS = "media_folders"
    private const val PREF_OPENED = "media_opened"

    /**
     * When to look after a message came. Most files are there within seconds, and
     * a sender who thinks better of it is quick as well.
     */
    private val LOOKS_MS =
        longArrayOf(1_500, 3_000, 5_000, 8_000, 12_000, 20_000, 30_000, 45_000, 60_000, 90_000, 120_000, 180_000, 300_000, 600_000)

    /** A message older than this gets no file any more. */
    private const val LOOK_BACK_MS = 24 * 60 * 60_000L

    /** A message is still waited for this long, once its chat is opened. */
    private const val OPENED_LOOK_BACK_MS = 7 * LOOK_BACK_MS

    /** A file written to this lately may not be complete. */
    private const val SETTLE_MS = 1_000L

    private val lock = Mutex()
    private val looks = ConcurrentHashMap<String, Job>()
    private val readers = ConcurrentHashMap<String, Pair<String, NewFiles>>()

    /** When a message reached this phone, by row: its own time says when it was sent. */
    private val arrived = ConcurrentHashMap<Long, LongRange>()

    // --- The folders ---

    fun folders(context: Context): Map<String, String> {
        val json = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(PREF_FOLDERS, null) ?: return emptyMap()
        return try {
            JSONObject(json).let { all -> all.keys().asSequence().associateWith { all.getString(it) } }
        } catch (e: Exception) {
            emptyMap()
        }
    }

    fun link(context: Context, packageName: String, tree: Uri) {
        context.contentResolver.takePersistableUriPermission(tree, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        save(context, folders(context) + (packageName to tree.toString()))
        readers -= packageName
    }

    fun unlink(context: Context, packageName: String) {
        val folders = folders(context)
        val tree = folders[packageName] ?: return
        save(context, folders - packageName)
        readers -= packageName
        looks.remove(packageName)?.cancel()
        if (tree !in folders(context).values) runCatching {
            context.contentResolver.releasePersistableUriPermission(Uri.parse(tree), Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
    }

    private fun save(context: Context, folders: Map<String, String>) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString(PREF_FOLDERS, JSONObject(folders).toString()).apply()
    }

    /** Whether the picked folder of [packageName] can still be read. */
    fun isReadable(context: Context, packageName: String): Boolean {
        val tree = folders(context)[packageName] ?: return false
        return try {
            PickedFolder(context, Uri.parse(tree)).let { it.children(it.root) != null }
        } catch (e: Exception) {
            false
        }
    }

    /** Where Android's file picker opens: at the chat app's own folder, if it has one. */
    fun pickIntent(packageName: String): Intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            putExtra(
                DocumentsContract.EXTRA_INITIAL_URI,
                DocumentsContract.buildDocumentUri(
                    "com.android.externalstorage.documents", "primary:Android/media/$packageName"
                )
            )
        }
    }

    // --- Taking what is there ---

    /**
     * [rows] came from [packageName]: looks for their files over the next minutes.
     * They came just now if [live]; if not, at some time since they were sent.
     */
    fun expect(context: Context, scope: CoroutineScope, packageName: String, rows: List<NotificationEntity>, live: Boolean) {
        if (packageName !in folders(context)) return
        val now = System.currentTimeMillis()
        val waiting = rows.filter { MediaKind.of(it.content) != null }
        if (waiting.isEmpty()) return
        if (arrived.size > 500) arrived.values.removeAll { it.last < now - LOOK_BACK_MS }
        for (row in waiting) arrived[row.id] = (if (live) now else minOf(row.timestamp, now))..now
        look(context, scope, packageName)
    }

    /**
     * The notification that held [rows] went away because their chat was opened,
     * [at] that moment. That is when a chat app downloads what it did not before.
     */
    fun opened(context: Context, scope: CoroutineScope, packageName: String, rows: List<NotificationEntity>, at: Long) {
        if (packageName !in folders(context)) return
        val waiting = rows.filter { MediaKind.of(it.content) != null && it.imagePath == null && it.attachmentPath == null }
        if (waiting.isEmpty()) return
        noteOpened(context, waiting.map { it.id }, at)
        look(context, scope, packageName)
    }

    /** On disk: Android may well stop this app before the file is there. */
    internal fun noteOpened(context: Context, ids: List<Long>, at: Long) = synchronized(this) {
        val all = openedChats(context).filterValues { it > at - LOOK_BACK_MS } + ids.associateWith { at }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString(PREF_OPENED, JSONObject(all.mapKeys { it.key.toString() }).toString()).apply()
    }

    private fun openedChats(context: Context): Map<Long, Long> = try {
        val json = JSONObject(context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(PREF_OPENED, null) ?: "{}")
        json.keys().asSequence().associate { it.toLong() to json.getLong(it) }
    } catch (e: Exception) {
        emptyMap()
    }

    private fun look(context: Context, scope: CoroutineScope, packageName: String) {
        looks.put(packageName, scope.launch {
            val began = SystemClock.elapsedRealtime()
            for (at in LOOKS_MS) {
                // From when the message came: a look itself takes a slow phone seconds.
                delay(began + at - SystemClock.elapsedRealtime())
                // A newer message starts this over, but never in the middle of a copy.
                if (withContext(NonCancellable) { take(context, packageName) } == 0) break
            }
        })?.cancel()
    }

    /** Looks once more in every folder, for what came while the app was not running. */
    suspend fun takeAll(context: Context) {
        for (packageName in folders(context).keys) take(context, packageName)
    }

    /** Copies the files of the messages that have none yet. Returns how many still have none. */
    suspend fun take(context: Context, packageName: String): Int = lock.withLock {
        val folder = folders(context)[packageName] ?: return 0
        val tree = PickedFolder(context, Uri.parse(folder))
        val files = readers[packageName]?.takeIf { it.first == folder }?.second
            ?: NewFiles(tree).also { readers[packageName] = folder to it }
        take(context, packageName, tree, files, System.currentTimeMillis())
    }

    internal suspend fun take(context: Context, packageName: String, tree: MediaTree, files: NewFiles, now: Long): Int {
        val dao = AppDatabase.getDatabase(context.applicationContext).notificationDao()
        val keepPhotos = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean("capture_photos_enabled", true)
        val opened = openedChats(context)
        val rows = dao.getWithoutFile(packageName, now - OPENED_LOOK_BACK_MS).filter { row ->
            if (row.timestamp < now - LOOK_BACK_MS && row.id !in opened) false
            else when (MediaKind.of(row.content)) {
                null -> false
                MediaKind.PHOTO, MediaKind.STICKER -> keepPhotos
                else -> true
            }
        }
        if (rows.isEmpty()) return 0
        val served = dao.getWithUnnamedPicture(packageName, now - LOOK_BACK_MS).filter { MediaKind.of(it.content) != null }
        fun waitingFor(row: NotificationEntity) = row.let {
            val came = arrived[it.id] ?: it.timestamp..it.timestamp
            MediaMatcher.Waiting(
                it.id, MediaKind.of(it.content)!!, it.content.orEmpty(),
                arrived = came.last, sent = came.first, deleted = it.recalledAt ?: Long.MAX_VALUE, opened = opened[it.id]
            )
        }
        val waiting = rows.map(::waitingFor)
        val fresh = files.since(
            waiting.minOf { if (it.sent < now - LOOK_BACK_MS) it.opened ?: it.sent else it.sent } - MediaMatcher.BEFORE_MS
        )
        if (fresh == null) {
            Log.w(TAG, "The folder of $packageName cannot be read")
            return 0
        }
        val known = dao.getFileNames(packageName, now - OPENED_LOOK_BACK_MS * 2).toSet()
        val candidates = fresh.filter { it.name !in known && it.modified <= now - SETTLE_MS && it.size > 0 }
            .map { MediaMatcher.Found(it.id, it.name, it.modified, it.size) }
        val kept = mutableListOf<Long>()
        for ((id, file) in MediaMatcher.match(waiting + served.map(::waitingFor), candidates)) {
            if (served.any { it.id == id }) dao.nameFile(id, file.name)
            else if (keep(context, tree, rows.first { it.id == id }, file)) kept += id
        }
        if (kept.isNotEmpty()) {
            Log.d(TAG, "Kept ${kept.size} file(s) $packageName downloaded")
            KeptFiles.makeRoom(context)
            NotificationEvents.emit(NotificationEvents.UPDATED, kept)
        }
        // Those whose time is up, or whose sender deleted them, are not waited for.
        return maxOf(0, waiting.count {
            it.arrived + MediaMatcher.AFTER_MS > now && it.deleted > now || (it.opened ?: 0) + MediaMatcher.OPENED_MS > now
        } - kept.size)
    }

    // --- Looking together with the user ---

    /** What could be the file of one message, or why there is none. */
    class Search(val state: String, val folder: String? = null, val files: List<MediaTree.Node> = emptyList())

    /**
     * Looks for the file of [row] once more. What cannot be told by time, such as
     * a photo that was only downloaded hours later, is for the user to tell.
     */
    suspend fun search(context: Context, row: NotificationEntity): Search {
        val folder = folders(context)[row.packageName] ?: return Search(OFF)
        val tree = PickedFolder(context, Uri.parse(folder))
        val name = tree.root.substringAfter(':')
        if (!isReadable(context, row.packageName)) return Search(LOST, name)
        take(context, row.packageName)
        val dao = AppDatabase.getDatabase(context.applicationContext).notificationDao()
        val now = dao.getById(row.id) ?: return Search(FOUND, name)
        if (now.imagePath != null || now.attachmentPath != null) return Search(FOUND, name)
        return Search(ON, name, candidates(context, tree, row))
    }

    /** The files [row] may have brought, the likeliest first. */
    internal suspend fun candidates(context: Context, tree: MediaTree, row: NotificationEntity): List<MediaTree.Node> {
        val kind = MediaKind.of(row.content) ?: return emptyList()
        val known = AppDatabase.getDatabase(context.applicationContext).notificationDao().getFileNames(row.packageName, 0).toSet()
        return NewFiles(tree).since(row.timestamp - MediaMatcher.BEFORE_MS).orEmpty()
            .filter { it.size > 0 && it.name !in known && kind.fits(it.name) }
            .sortedBy { it.modified }
            .take(MAX_CANDIDATES)
    }

    /** Keeps the file the user pointed at in the chat app's folder. */
    suspend fun choose(context: Context, row: NotificationEntity, file: String, name: String): Boolean {
        val folder = folders(context)[row.packageName] ?: return false
        return choose(context, PickedFolder(context, Uri.parse(folder)), row, file, name)
    }

    internal suspend fun choose(context: Context, tree: MediaTree, row: NotificationEntity, file: String, name: String): Boolean =
        lock.withLock { keep(context, tree, row, MediaMatcher.Found(file, name, 0)) }.also { if (it) changed(context, row.id) }

    /** Keeps a file the user picked anywhere on the phone. */
    suspend fun choose(context: Context, row: NotificationEntity, file: Uri): Boolean {
        val type = context.contentResolver.getType(file) ?: FileType.UNKNOWN
        val stream = context.contentResolver.openInputStream(file) ?: return false
        val done = stream.use {
            if (type.startsWith("image/") && MediaKind.of(row.content) != MediaKind.DOCUMENT) {
                val images = NotificationImageStore(context)
                val path = images.keep(it) ?: return false
                val dao = AppDatabase.getDatabase(context.applicationContext).notificationDao()
                (dao.attachImage(row.id, path) > 0).also { kept -> if (!kept) images.delete(path) }
            } else {
                val path = FileStore(context).save(it, "file.${FileType.extension(type)}") ?: return false
                attach(context, row.id, path, type, null)
            }
        }
        if (done) changed(context, row.id)
        return done
    }

    private suspend fun changed(context: Context, rowId: Long) {
        KeptFiles.makeRoom(context)
        NotificationEvents.emit(NotificationEvents.UPDATED, listOf(rowId))
    }

    /** Android's own picker for one file of the kind [row] speaks of. */
    fun pickFileIntent(row: NotificationEntity): Intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
        addCategory(Intent.CATEGORY_OPENABLE)
        type = when (MediaKind.of(row.content)) {
            MediaKind.PHOTO, MediaKind.STICKER -> "image/*"
            MediaKind.VIDEO -> "video/*"
            MediaKind.VOICE, MediaKind.AUDIO -> "audio/*"
            else -> "*/*"
        }
    }

    /** A small picture of a photo in the chat app's folder; null for anything else. */
    fun preview(context: Context, packageName: String, file: String): ByteArray? {
        val folder = folders(context)[packageName] ?: return null
        return try {
            PickedFolder(context, Uri.parse(folder)).open(file)?.use { NotificationImageStore(context).preview(it) }
        } catch (e: Exception) {
            null
        }
    }

    const val OFF = "off"
    const val LOST = "lost"
    const val ON = "on"
    const val FOUND = "found"
    private const val MAX_CANDIDATES = 30

    private suspend fun keep(context: Context, tree: MediaTree, row: NotificationEntity, file: MediaMatcher.Found): Boolean {
        val dao = AppDatabase.getDatabase(context.applicationContext).notificationDao()
        val images = NotificationImageStore(context)
        val type = FileType.of(file.name)
        if (type.startsWith("image/") && MediaKind.of(row.content) != MediaKind.DOCUMENT) {
            val path = read(tree, file, images::keep) ?: return false
            if (dao.attachImage(row.id, path) == 0) return false.also { images.delete(path) }
            dao.nameFile(row.id, file.name)
            return true
        }
        val path = read(tree, file) { FileStore(context).save(it, file.name) } ?: return false
        return attach(context, row.id, path, type, file.name)
    }

    /** Null when [file] is not there any more: its sender, or the owner, may just have deleted it. */
    private fun read(tree: MediaTree, file: MediaMatcher.Found, keep: (InputStream) -> String?): String? = try {
        tree.open(file.id)?.use(keep)
    } catch (e: Exception) {
        Log.w(TAG, "A downloaded file cannot be opened: ${e.message}")
        null
    }

    /** Ties the copy at [path] to its row, for a video with a picture of it. */
    suspend fun attach(context: Context, rowId: Long, path: String, type: String, name: String?): Boolean {
        val dao = AppDatabase.getDatabase(context.applicationContext).notificationDao()
        if (dao.attachFile(rowId, path, type, name) == 0) {
            // Deleted from the archive in the meantime.
            File(path).delete()
            return false
        }
        if (type.startsWith("video/")) {
            val images = NotificationImageStore(context)
            frameOf(path)?.let { images.keep(it) }?.let { if (dao.attachImage(rowId, it) == 0) images.delete(it) }
        }
        return true
    }

    private fun frameOf(video: String): Bitmap? {
        val reader = MediaMetadataRetriever()
        return try {
            reader.setDataSource(video)
            reader.getFrameAtTime(0)
        } catch (e: Exception) {
            null
        } finally {
            runCatching { reader.release() }
        }
    }
}
