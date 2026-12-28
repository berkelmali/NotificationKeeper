package com.example.notification_keeper.media

import android.content.Context
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import java.io.ByteArrayInputStream
import java.io.File
import java.io.FileNotFoundException
import java.io.IOException
import java.io.InputStream

/** Files in a chat app's folder in, copies next to their messages out. */
@RunWith(RobolectricTestRunner::class)
class DownloadedMediaTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private val dao get() = AppDatabase.getDatabase(context).notificationDao()

    @After
    fun stop() = AppDatabase.forget()

    /** A folder as the chat app keeps it: paths, when each was written, and what is read again. */
    private class Folder : MediaTree {
        val files = LinkedHashMap<String, Long>()
        val folders = LinkedHashMap<String, Long>().apply { put("", T0 - DAY) }
        val read = mutableListOf<String>()

        /** What a file is when it is opened, if not its own name. */
        val content = HashMap<String, () -> InputStream>()

        fun put(path: String, at: Long) {
            files[path] = at
            var folder = path
            var added = at
            do {
                folder = folder.substringBeforeLast('/', "")
                val known = folder in folders
                folders[folder] = maxOf(folders[folder] ?: 0, added)
                // Only the folder that something was put in says so.
                added = if (known) 0 else at
            } while (folder.isNotEmpty())
        }

        override val root = ""
        override fun modified(folder: String) = folders[folder]
        override fun open(file: String): InputStream =
            content[file]?.invoke() ?: ByteArrayInputStream("content of $file".toByteArray())
        override fun children(folder: String): List<MediaTree.Node> {
            read += folder
            fun isIn(path: String) = path.isNotEmpty() && path.substringBeforeLast('/', "") == folder
            return folders.keys.filter(::isIn).map { MediaTree.Node(it, it.substringAfterLast('/'), true, folders[it]!!, 0) } +
                files.keys.filter(::isIn).map { MediaTree.Node(it, it.substringAfterLast('/'), false, files[it]!!, 20) }
        }
    }

    private fun message(text: String, at: Long, starred: Boolean = false, deleted: Boolean = false): Long = runBlocking {
        dao.insert(
            NotificationEntity(
                packageName = APP, title = "Ayşe", content = text, subText = null, timestamp = T0 + at, category = "msg",
                groupKey = null, isGroupSummary = false, messagingUser = "Ayşe", isStarred = starred,
                recalledAt = if (deleted) T0 + at + 5_000 else null,
            )
        )
    }

    private fun row(id: Long) = runBlocking { dao.getById(id)!! }

    @Test
    fun `a voice message is copied, and stays when the chat app deletes its own`() = runBlocking {
        val folder = Folder().apply { put("Voice Notes/202651/PTT-1.opus", T0 - DAY) }
        val files = NewFiles(folder)
        val voice = message("🎤 Sesli mesaj (0:05)", 0)
        assertEquals("not there yet", 1, DownloadedMedia.take(context, APP, folder, files, T0 + 1_500))
        folder.put("Voice Notes/202652/PTT-2.opus", T0 + 3_000)
        assertEquals(0, DownloadedMedia.take(context, APP, folder, files, T0 + 5_000))
        folder.files.clear()
        val kept = row(voice)
        assertEquals("content of Voice Notes/202652/PTT-2.opus", File(kept.attachmentPath!!).readText())
        assertEquals("audio/ogg", kept.attachmentType)
        assertEquals("PTT-2.opus", kept.attachmentName)
    }

    @Test
    fun `one file is one message's`() = runBlocking {
        val folder = Folder()
        val files = NewFiles(folder)
        val first = message("🎥 Video", 0)
        folder.put("Video/VID-1.mp4", T0 + 1_000)
        DownloadedMedia.take(context, APP, folder, files, T0 + 5_000)
        val second = message("🎥 Video", 6_000)
        DownloadedMedia.take(context, APP, folder, files, T0 + 9_000)
        assertNotNull(row(first).attachmentPath)
        assertNull(row(second).attachmentPath)
        // Not even once the user threw the copy away.
        dao.clearFiles(listOf(first))
        DownloadedMedia.take(context, APP, folder, files, T0 + 10_000)
        assertNull(row(first).attachmentPath)
        assertNull(row(second).attachmentPath)
    }

    @Test
    fun `the file of a sticker that came with its notification is not the next one's`() = runBlocking {
        val folder = Folder()
        val files = NewFiles(folder)
        val first = message("💟 Bir çıkartma gönderdi", 0)
        dao.attachImage(first, "/kept.png")
        val second = message("💟 Bir çıkartma gönderdi", 5_000)
        folder.put("Stickers/STK-1.webp", T0 + 500)
        folder.put("Stickers/STK-2.webp", T0 + 5_500)
        DownloadedMedia.take(context, APP, folder, files, T0 + 9_000)
        assertEquals("/kept.png", row(first).imagePath)
        assertEquals("STK-1.webp", row(first).attachmentName)
        // Robolectric makes a picture of anything, so the name is what tells.
        assertEquals("STK-2.webp", row(second).attachmentName)
    }

    @Test
    fun `a photo of days ago is kept when its chat is opened`() = runBlocking {
        val folder = Folder()
        val files = NewFiles(folder)
        val photo = message("📷 Bir fotoğraf gönderdi", 0)
        val opened = T0 + 2 * DAY
        folder.put("Images/IMG-0.jpg", opened - 3_600_000)
        DownloadedMedia.take(context, APP, folder, files, opened - 1_000)
        assertNull(row(photo).imagePath)
        DownloadedMedia.noteOpened(context, listOf(photo), opened)
        assertEquals("not there yet", 1, DownloadedMedia.take(context, APP, folder, files, opened + 1_500))
        folder.put("Images/IMG-1.jpg", opened + 3_000)
        assertEquals(0, DownloadedMedia.take(context, APP, folder, files, opened + 5_000))
        assertEquals("IMG-1.jpg", row(photo).attachmentName)
        val next = message("📷 Bir fotoğraf gönderdi", 1_000)
        DownloadedMedia.noteOpened(context, listOf(next), opened + 1_000)
        DownloadedMedia.take(context, APP, folder, files, opened + 9_000)
        assertNull("one file is one message's", row(next).imagePath)
    }

    @Test
    fun `a photo that was downloaded hours later is for the user to point at`() = runBlocking {
        val folder = Folder()
        folder.put("Images/IMG-0.jpg", T0 - 60_000)
        val photo = message("📷 Bir fotoğraf gönderdi", 0)
        folder.put("Images/Private/IMG-2.jpg", T0 + 3 * 3_600_000)
        folder.put("Images/IMG-1.jpg", T0 + 2 * 3_600_000)
        folder.put("Video/VID-1.mp4", T0 + 2 * 3_600_000)
        DownloadedMedia.take(context, APP, folder, NewFiles(folder), T0 + 4 * 3_600_000)
        assertNull(row(photo).imagePath)
        val found = DownloadedMedia.candidates(context, folder, row(photo))
        assertEquals(listOf("IMG-1.jpg", "IMG-2.jpg"), found.map { it.name })
        assertTrue(DownloadedMedia.choose(context, folder, row(photo), found[0].id, found[0].name))
        assertNotNull(row(photo).imagePath)
        val next = message("📷 Bir fotoğraf gönderdi", 1_000)
        assertEquals("one file is one message's", listOf("IMG-2.jpg"), DownloadedMedia.candidates(context, folder, row(next)).map { it.name })
    }

    @Test
    fun `what the owner sent, status updates and half a file are left alone`() = runBlocking {
        val folder = Folder()
        val video = message("🎥 Video", 0)
        folder.put("Video/Sent/VID-1.mp4", T0 + 1_000)
        folder.put(".Statuses/VID-2.mp4", T0 + 1_000)
        folder.put("Video/VID-3.mp4", T0 + 4_500)
        val files = NewFiles(folder)
        assertEquals(1, DownloadedMedia.take(context, APP, folder, files, T0 + 5_000))
        assertNull(row(video).attachmentPath)
        assertEquals(0, DownloadedMedia.take(context, APP, folder, files, T0 + 9_000))
        assertEquals("VID-3.mp4", row(video).attachmentName)
    }

    @Test
    fun `only folders with something new are read again`() {
        val folder = Folder()
        for (week in 1..30) folder.put("Voice Notes/2026$week/PTT-$week.opus", T0 - DAY)
        val files = NewFiles(folder)
        assertEquals(0, files.since(T0)!!.size)
        folder.read.clear()
        folder.put("Voice Notes/202630/PTT-new.opus", T0 + 1_000)
        assertEquals(listOf("PTT-new.opus"), files.since(T0)!!.map { it.name })
        assertEquals(listOf("Voice Notes/202630"), folder.read)
    }

    @Test
    fun `a new week is noticed, and years of old ones are not looked at`() {
        val folder = Folder()
        for (week in 10..40) folder.put("Voice Notes/2026$week/PTT-$week.opus", T0 - DAY)
        val files = NewFiles(folder)
        files.since(T0)
        assertEquals(listOf("", "Voice Notes", "Voice Notes/202639", "Voice Notes/202640"), folder.read)
        folder.put("Voice Notes/202641/PTT-new.opus", T0 + 1_000)
        assertEquals(listOf("PTT-new.opus"), files.since(T0)!!.map { it.name })
        folder.put("Voice Notes/202641/PTT-newer.opus", T0 + 2_000)
        assertEquals(2, files.since(T0)!!.size)
    }

    @Test
    fun `room is made by the oldest, not by what is starred or was deleted by its sender`() = runBlocking {
        context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE).edit()
            .putInt(KeptFiles.PREF_LIMIT_MB, 1).commit()
        suspend fun withFile(id: Long): Long {
            val path = FileStore(context).save(ByteArrayInputStream(ByteArray(340_000)), "a.mp4")!!
            dao.attachFile(id, path, "video/mp4", null)
            return id
        }
        val starred = withFile(message("🎥 1", 0, starred = true))
        val deleted = withFile(message("🎥 2", 1_000, deleted = true))
        val old = withFile(message("🎥 3", 2_000))
        val new = withFile(message("🎥 4", 3_000))
        assertEquals(1, KeptFiles.makeRoom(context))
        assertNull(row(old).attachmentPath)
        for (id in listOf(starred, deleted, new)) assertTrue(File(row(id).attachmentPath!!).exists())
        assertEquals("the message itself stays", 4, dao.getCount())
    }

    @Test
    fun `a file that is gone when it is opened is one message's loss`() = runBlocking {
        val folder = Folder()
        val photo = message("📷 Bir fotoğraf gönderdi", 0)
        val voice = message("🎤 Sesli mesaj (0:05)", 100)
        val video = message("🎥 Video", 200)
        folder.put("Images/IMG-1.jpg", T0 + 1_000)
        folder.put("Voice Notes/202652/PTT-1.opus", T0 + 1_100)
        folder.put("Video/VID-1.mp4", T0 + 1_200)
        folder.content["Images/IMG-1.jpg"] = { throw FileNotFoundException("deleted by its sender") }
        folder.content["Voice Notes/202652/PTT-1.opus"] = {
            object : InputStream() {
                override fun read(): Int = throw IOException("deleted half way")
            }
        }
        DownloadedMedia.take(context, APP, folder, NewFiles(folder), T0 + 5_000)
        assertNull(row(photo).imagePath)
        assertNull(row(voice).attachmentPath)
        assertNotNull(row(video).attachmentPath)
        assertFalse(DownloadedMedia.choose(context, folder, row(photo), "Images/IMG-1.jpg", "IMG-1.jpg"))
    }

    @Test
    fun `a picture larger than any photo is not read to its end`() = runBlocking {
        val folder = Folder()
        val photo = message("📷 Bir fotoğraf gönderdi", 0)
        folder.put("Images/IMG-1.jpg", T0 + 1_000)
        folder.content["Images/IMG-1.jpg"] = {
            object : InputStream() {
                private var left = 100 * 1024 * 1024
                override fun read() = throw UnsupportedOperationException()
                override fun read(b: ByteArray, off: Int, len: Int): Int {
                    left -= len
                    if (left < 0) throw AssertionError("still reading")
                    return len
                }
            }
        }
        DownloadedMedia.take(context, APP, folder, NewFiles(folder), T0 + 5_000)
        assertNull(row(photo).imagePath)
        assertEquals("nothing is left of it", emptyList<String>(), context.cacheDir.list().orEmpty().filter { it.startsWith("picture") })
    }

    @Test
    fun `a file that is too large is not kept in part`() {
        val store = FileStore(context)
        assertNull(store.save(ByteArrayInputStream(ByteArray(5_000)), "a.mp4", limit = 4_000))
        assertFalse(store.files().any())
    }

    private companion object {
        const val APP = "com.whatsapp"
        const val T0 = 1_800_000_000_000L
        const val DAY = 24 * 60 * 60_000L
    }
}
