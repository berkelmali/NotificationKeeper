package com.example.notification_keeper.backup

import android.content.Context
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.data.restore.Restore
import com.example.notification_keeper.media.FileStore
import com.example.notification_keeper.media.KeptFiles
import com.example.notification_keeper.service.NotificationImageStore
import kotlinx.coroutines.runBlocking
import org.json.JSONObject
import org.junit.After
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import java.io.File
import kotlin.random.Random

/** Photos and files, from one phone's archive through a backup into another's. */
@RunWith(RobolectricTestRunner::class)
class MediaBackupTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private val dao get() = AppDatabase.getDatabase(context).notificationDao()
    private val rows get() = runBlocking { dao.getAll() }.sortedBy { it.id }
    private val backup get() = File(context.cacheDir, "a.nkbackup")
    private val contents = mutableMapOf<String, ByteArray>()

    @After
    fun stop() = AppDatabase.forget()

    private fun row(text: String, at: Long, image: String? = null, file: String? = null, type: String? = null, name: String? = null) =
        NotificationEntity(
            packageName = "com.whatsapp", title = "Ayşe", content = text, subText = null, timestamp = at, category = "msg",
            groupKey = null, isGroupSummary = false, messagingUser = "Ayşe",
            imagePath = image, attachmentPath = file, attachmentType = type, attachmentName = name,
        )

    private fun file(dir: String, name: String, size: Int): String {
        val file = File(context.filesDir, dir).apply { mkdirs() }.let { File(it, name) }
        contents[name] = Random(size).nextBytes(size).also(file::writeBytes)
        return file.path
    }

    private fun photo(name: String, size: Int = 1_000) = file(NotificationImageStore.DIR_NAME, name, size)
    private fun kept(name: String, size: Int) = file(FileStore.DIR_NAME, name, size)

    /** An album of two, a sticker, a video longer than any buffer, and what has nothing with it. */
    private fun fill() = runBlocking {
        dao.insertAll(
            listOf(
                row("📷", 1_000, photo("one.jpg")),
                row("📷", 1_000, photo("two.jpg", 2_000)),
                row("Merhaba", 2_000),
                row("Çıkartma", 3_000, photo("three-cutout.webp", 15)),
                row("🎥 Video", 4_000, photo("frame.jpg", 16), kept("four.mp4", 300_000), "video/mp4", "VID-1.mp4"),
                row("📷 Photo", 5_000, photo("five.jpg", 1), name = "IMG-5.jpg"),
            )
        )
    }

    private fun write(password: String?, withFiles: Boolean = true) = runBlocking {
        val keys = password?.let { BackupWriter.deriveKeys(it, iterations = 10) }
        backup.outputStream().use { BackupWriter.write(context, keys, it, withFiles = withFiles) }
    }

    /** Another phone, with nothing on it. */
    private fun startOver() = runBlocking {
        dao.deleteAll()
        KeptFiles.deleteAll(context)
    }

    private fun items() = rows.map {
        mapOf(
            "packageName" to it.packageName, "title" to it.title, "content" to it.content, "timestamp" to it.timestamp,
            "category" to it.category, "messagingUser" to it.messagingUser,
        )
    }

    private fun restore(items: List<Map<String, Any?>>, password: String?) = runBlocking {
        MediaBackup.restore(context, backup, password, Restore.add(dao, items).ids)
    }

    private fun bytesOf(path: String?) = File(path!!).readBytes()

    private fun checkAll() {
        assertEquals(6, rows.size)
        assertArrayEquals(contents["one.jpg"], bytesOf(rows[0].imagePath))
        assertArrayEquals(contents["two.jpg"], bytesOf(rows[1].imagePath))
        assertEquals(null, rows[2].imagePath)
        assertTrue(rows[3].imagePath!!.endsWith("-cutout.webp"))
        assertArrayEquals(contents["frame.jpg"], bytesOf(rows[4].imagePath))
        assertArrayEquals(contents["four.mp4"], bytesOf(rows[4].attachmentPath))
        assertEquals("video/mp4" to "VID-1.mp4", rows[4].attachmentType to rows[4].attachmentName)
        assertEquals("a photo from the app's folder is not taken a second time", "IMG-5.jpg", rows[5].attachmentName)
        assertEquals("nothing lies around", 6, KeptFiles.stats(context).first)
        assertTrue(File(context.cacheDir, MediaBackup.FOLDER).list().isNullOrEmpty())
    }

    @Test
    fun `everything comes back on another phone, with a password and without`() {
        for (password in listOf("parola", null)) {
            startOver()
            fill()
            val items = items()
            write(password)
            startOver()
            val done = restore(items, password)
            assertEquals(6 to 0, done.added to done.known)
            checkAll()
            startOver()
        }
    }

    @Test
    fun `the files of a backup from before its text was compressed come back too`() {
        fill()
        val items = items()
        write("parola")
        // They are locked and sealed as they were: only the text changed, and its name.
        val bytes = backup.readBytes()
        backup.writeBytes("NKENC3".toByteArray() + bytes.copyOfRange(6, bytes.size))
        startOver()
        assertEquals(6, restore(items, "parola").added)
        checkAll()
    }

    @Test
    fun `without the files it is the backup it always was, and with them its first line is`() {
        fill()
        write(null, withFiles = false)
        val before = backup.readText()
        assertFalse(before.contains('\n'))
        assertFalse(JSONObject(before.removePrefix("NKPLAIN1:")).has("files"))
        write(null)
        val line = backup.readBytes().let { String(it, 0, it.indexOf('\n'.code.toByte())) }
        assertEquals(6, JSONObject(line.removePrefix("NKPLAIN1:")).getInt("files"))
    }

    @Test
    fun `a notification that is here without its photo gets it, one that has it keeps its own`() = runBlocking {
        fill()
        val items = items()
        write("parola")
        dao.clearFiles(listOf(rows[0].id))
        val own = rows[1].imagePath
        val done = restore(items, "parola")
        assertEquals(1 to 5, done.added to done.known)
        assertEquals(6, rows.size)
        assertArrayEquals(contents["one.jpg"], bytesOf(rows[0].imagePath))
        assertEquals(own, rows[1].imagePath)
    }

    @Test
    fun `a file that was changed is left out, and the others come`() {
        fill()
        val items = items()
        write("parola")
        val bytes = backup.readBytes()
        // Well inside the video, which is by far the largest.
        bytes[bytes.size - 100_000] = (bytes[bytes.size - 100_000] + 1).toByte()
        backup.writeBytes(bytes)
        startOver()
        assertEquals(5, restore(items, "parola").added)
        assertEquals(null, rows[4].attachmentPath)
        assertEquals(5, KeptFiles.stats(context).first)
    }

    @Test
    fun `what was cut off costs what was not written, no more`() {
        fill()
        val items = items()
        write("parola")
        backup.writeBytes(backup.readBytes().dropLast(4_000).toByteArray())
        startOver()
        // The oldest are at the end; the cut is in the video, right after the newest photo.
        val added = restore(items, "parola").added
        assertEquals(1, added)
        assertArrayEquals(contents["five.jpg"], bytesOf(rows[5].imagePath))
        assertEquals(added, KeptFiles.stats(context).first)
        assertEquals("the messages are all there", 6, rows.size)
    }

    @Test
    fun `the files of another backup with the same password are refused`() {
        fill()
        val items = items()
        write("parola")
        val files = backup.readBytes().let { it.copyOfRange(it.indexOf('\n'.code.toByte()), it.size) }
        write("parola")
        val line = backup.readBytes().let { it.copyOfRange(0, it.indexOf('\n'.code.toByte())) }
        backup.writeBytes(line + files)
        startOver()
        assertEquals(0, restore(items, "parola").added)
        assertEquals(0, KeptFiles.stats(context).first)
    }

    @Test
    fun `a name in a backup cannot lead out of the app's folder`() {
        val evil = File(context.cacheDir, "x").apply { writeText("x") }
        val out = File(context.cacheDir, "b.nkbackup").outputStream()
        out.use {
            it.write("NKPLAIN1:{}".toByteArray())
            MediaBackup.write(listOf(MediaBackup.Entry(0, evil, false, "a/b", "../../databases/x")), MediaBackup.Lock(null, null), it)
        }
        runBlocking {
            val id = dao.insert(row("Belge", 1))
            val done = MediaBackup.restore(context, File(context.cacheDir, "b.nkbackup"), null, longArrayOf(id))
            assertEquals(1, done.added)
        }
        val path = File(rows.single().attachmentPath!!)
        assertEquals(File(context.filesDir, FileStore.DIR_NAME).canonicalPath, path.canonicalFile.parent)
        assertTrue(path.name.endsWith(".bin"))
    }

    @Test
    fun `the room the user allows for files holds here too`() {
        fill()
        val items = items()
        write(null)
        startOver()
        context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE).edit().putInt(KeptFiles.PREF_LIMIT_MB, 1).commit()
        restore(items, null)
        assertEquals("all of it fits", 6, KeptFiles.stats(context).first)
    }
}
