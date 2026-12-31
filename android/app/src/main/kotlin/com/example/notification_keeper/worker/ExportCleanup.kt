package com.example.notification_keeper.worker

import com.example.notification_keeper.backup.MediaBackup
import java.io.File

/**
 * Deletes the files that only existed to pass something on: exports, backups,
 * shared photos, and the copy made of a backup picked for a restore.
 *
 * They are plain copies of the archive in the app's cache, and nobody needs
 * them once the other app has read them. Left there, a code the shredder
 * destroyed or a notification deleted from the archive would live on in them.
 */
object ExportCleanup {
    /** Long enough for the other app to finish reading, even a slow upload. */
    const val GRACE_MS = 60 * 60 * 1000L

    /** What this app writes to be shared. */
    private val written = Regex("""notifications_export\.(csv|json)|notification_keeper_backup_\d+\.nkbackup""")

    /**
     * Where chats are written to be shared, where the share sheet and the file
     * picker keep their copies, and where a restore that was cut off left a file.
     */
    private val folders = listOf("exports", "share_plus", "file_picker", MediaBackup.FOLDER)

    /** Deletes those last written [olderThanMs] ago or longer; returns how many that were. */
    fun run(cacheDir: File, now: Long, olderThanMs: Long = GRACE_MS): Int {
        val copies = cacheDir.listFiles { file -> written.matches(file.name) }.orEmpty().toList() +
            folders.flatMap { folder -> File(cacheDir, folder).walkTopDown().filter { it.isFile } }
        return copies.count { it.lastModified() <= now - olderThanMs && it.delete() }
    }
}
