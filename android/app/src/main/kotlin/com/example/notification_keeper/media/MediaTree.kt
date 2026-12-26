package com.example.notification_keeper.media

import android.content.Context
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import java.io.InputStream

/** A folder with folders in it, as far as this app may look into it. */
interface MediaTree {
    class Node(val id: String, val name: String, val isFolder: Boolean, val modified: Long, val size: Long)

    val root: String

    /** What is in a folder; null when it cannot be read (any more). */
    fun children(folder: String): List<Node>?

    /** When something was last added to a folder, 0 if that is not known. Null when it is gone. */
    fun modified(folder: String): Long?

    fun open(file: String): InputStream?
}

/**
 * A folder the user picked in Android's own file picker. That is the only way in
 * without asking for access to every photo and video on the phone, and it can be
 * taken back in one tap.
 */
class PickedFolder(context: Context, private val tree: Uri) : MediaTree {
    private val resolver = context.contentResolver

    override val root: String = DocumentsContract.getTreeDocumentId(tree)

    fun uri(document: String): Uri = DocumentsContract.buildDocumentUriUsingTree(tree, document)

    override fun children(folder: String): List<MediaTree.Node>? = try {
        resolver.query(
            DocumentsContract.buildChildDocumentsUriUsingTree(tree, folder),
            arrayOf(
                Document.COLUMN_DOCUMENT_ID, Document.COLUMN_DISPLAY_NAME, Document.COLUMN_MIME_TYPE,
                Document.COLUMN_LAST_MODIFIED, Document.COLUMN_SIZE,
            ),
            null, null, null,
        )?.use { rows ->
            buildList {
                while (rows.moveToNext()) {
                    add(
                        MediaTree.Node(
                            id = rows.getString(0),
                            name = rows.getString(1).orEmpty(),
                            isFolder = rows.getString(2) == Document.MIME_TYPE_DIR,
                            modified = rows.getLong(3),
                            size = rows.getLong(4),
                        )
                    )
                }
            }
        }
    } catch (e: Exception) {
        null
    }

    override fun modified(folder: String): Long? = try {
        resolver.query(uri(folder), arrayOf(Document.COLUMN_LAST_MODIFIED), null, null, null)
            ?.use { if (it.moveToFirst()) it.getLong(0) else null }
    } catch (e: Exception) {
        null
    }

    override fun open(file: String): InputStream? = resolver.openInputStream(uri(file))
}

/**
 * Finds what was added to a [tree] lately. Such a folder can hold tens of
 * thousands of files, so it is read through once; after that only the folders
 * that something was added to are read again.
 */
class NewFiles(private val tree: MediaTree) {
    /** Every folder worth reading, and how deep it is. */
    private val folders = LinkedHashMap<String, Int>()

    /** The files written at or after [since]; null when the folder cannot be read. */
    fun since(since: Long): List<MediaTree.Node>? {
        val files = mutableListOf<MediaTree.Node>()
        if (folders.isEmpty()) return if (read(tree.root, 0, since, files)) files else null
        for ((folder, depth) in folders.toList()) {
            val modified = tree.modified(folder)
            if (modified == null && folder == tree.root) {
                folders.clear()
                return null
            }
            if (modified == null) folders -= folder
            else if (modified == 0L || modified >= since - CLOCK_SLACK_MS) read(folder, depth, since, files)
        }
        return files
    }

    /** Takes the new files of [folder], and reads the folders in it that are not known yet. */
    private fun read(folder: String, depth: Int, since: Long, files: MutableList<MediaTree.Node>): Boolean {
        val children = tree.children(folder) ?: return false
        folders[folder] = depth
        // Voice messages have a folder for every week ("202652"), years of them.
        // Nothing is added to the old ones.
        val weeks = children.filter { it.isFolder && week.matches(it.name) }.map { it.name }.sorted()
        val over = weeks.dropLast(2).toSet()
        folders.keys.removeAll { it.substringAfterLast('/') in over && it.startsWith(folder) }
        for (child in children) {
            if (!child.isFolder) {
                if (child.modified >= since && !child.name.startsWith(".")) files += child
            } else if (depth < MAX_DEPTH && child.id !in folders && child.name !in over && isWorthReading(child.name)) {
                read(child.id, depth + 1, since, files)
            }
        }
        return true
    }

    companion object {
        private const val MAX_DEPTH = 6
        private const val CLOCK_SLACK_MS = 5_000L
        private val week = Regex("20\\d{4}")

        // What the owner sent, other people's status updates, and profile
        // pictures are not what a message brought.
        private val skipped = setOf("sent", "databases", "backups", "wallpaper", "cache")

        fun isWorthReading(folder: String): Boolean {
            val name = folder.lowercase()
            return !name.startsWith(".") && name !in skipped && "profile" !in name
        }
    }
}
