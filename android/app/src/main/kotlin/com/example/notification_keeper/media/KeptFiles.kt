package com.example.notification_keeper.media

import android.content.Context
import android.util.Log
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.service.NotificationEvents
import com.example.notification_keeper.service.NotificationImageStore
import java.io.File
import java.io.InputStream
import java.util.UUID

/**
 * The app's own copies of videos, voice messages and documents. Unlike photos
 * they are kept as they are.
 */
class FileStore(private val context: Context) {
    private val dir: File
        get() = File(context.filesDir, DIR_NAME).apply { if (!exists()) mkdirs() }

    /** Copies [input] and returns where to, or null when it is empty, too large or breaks off. */
    fun save(input: InputStream, name: String, limit: Long = MAX_BYTES): String? {
        val extension = name.substringAfterLast('.', "").filter { it.isLetterOrDigit() }.take(8).ifEmpty { "bin" }
        val file = File(dir, "${UUID.randomUUID()}.$extension")
        return try {
            copy(input, file, limit)
            file.absolutePath
        } catch (e: Exception) {
            Log.w(TAG, "Could not keep a file: ${e.message}")
            file.delete()
            null
        }
    }

    fun files(): List<File> = dir.listFiles()?.filter { it.isFile }.orEmpty()

    fun deleteAll() = files().forEach { it.delete() }

    private class NotKept : Exception("empty or too large")

    companion object {
        private const val TAG = "FileStore"
        const val DIR_NAME = "notification_files"

        /** Larger ones stay where the chat app has them. */
        const val MAX_BYTES = 200L * 1024 * 1024

        /** Throws when [input] is empty, larger than [limit] or breaks off. */
        fun copy(input: InputStream, to: File, limit: Long) {
            var size = 0L
            to.outputStream().use { out ->
                val buffer = ByteArray(64 * 1024)
                while (true) {
                    val read = input.read(buffer)
                    if (read < 0) break
                    size += read
                    if (size > limit) throw NotKept()
                    out.write(buffer, 0, read)
                }
            }
            if (size == 0L) throw NotKept()
        }
    }
}

/** Everything the archive keeps besides text: photos, and the files of [FileStore]. */
object KeptFiles {
    /** How much room it may take, in MB; 0 for as much as it needs. */
    const val PREF_LIMIT_MB = "media_limit_mb"
    private const val PREFS = "notification_keeper_prefs"

    /** A row goes, and what was kept with it. */
    fun delete(row: NotificationEntity) {
        for (path in listOfNotNull(row.imagePath, row.attachmentPath)) runCatching { File(path).delete() }
    }

    fun deleteAll(context: Context) {
        NotificationImageStore(context).deleteAll()
        FileStore(context).deleteAll()
    }

    /** How many there are, and their size in bytes. */
    fun stats(context: Context): Pair<Int, Long> {
        val (photos, photoBytes) = NotificationImageStore(context).stats()
        val files = FileStore(context).files()
        return photos + files.size to photoBytes + files.sumOf { it.length() }
    }

    /**
     * Makes room when there is more than the user allows: the oldest go first.
     * What is starred stays, and what its sender deleted, since this may be the
     * last copy. The messages themselves stay in any case. Returns how many
     * lost their file.
     */
    suspend fun makeRoom(context: Context): Int {
        val limit = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getInt(PREF_LIMIT_MB, 0) * 1024L * 1024L
        if (limit <= 0) return 0
        var size = stats(context).second
        if (size <= limit) return 0
        val dao = AppDatabase.getDatabase(context.applicationContext).notificationDao()
        val gone = mutableListOf<Long>()
        for (row in dao.getRemovableFiles()) {
            if (size <= limit) break
            size -= listOfNotNull(row.imagePath, row.attachmentPath).sumOf { File(it).length() }
            delete(row)
            gone += row.id
        }
        if (gone.isEmpty()) return 0
        dao.clearFiles(gone)
        NotificationEvents.emit(NotificationEvents.UPDATED, gone)
        return gone.size
    }
}
