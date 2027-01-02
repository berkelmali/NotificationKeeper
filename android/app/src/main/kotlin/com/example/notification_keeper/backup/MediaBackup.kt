package com.example.notification_keeper.backup

import android.content.Context
import android.util.Log
import com.example.notification_keeper.data.dao.NotificationDao
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.media.FileStore
import com.example.notification_keeper.media.KeptFiles
import com.example.notification_keeper.service.NotificationImageStore
import org.json.JSONObject
import java.io.BufferedInputStream
import java.io.DataInputStream
import java.io.EOFException
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.nio.ByteBuffer
import java.security.MessageDigest
import java.util.UUID
import javax.crypto.Cipher
import javax.crypto.Mac
import javax.crypto.spec.IvParameterSpec
import javax.crypto.spec.SecretKeySpec

/**
 * The photos and files of a backup. They come after its text, which is one line
 * and the same as in a backup without them:
 *
 * ```text
 * <NKPLAIN1:... or NKENC4:...> \n
 * for each file:  iv (16) | length (8) | content | seal (32)
 * at the end:     iv (16) | 0 (8)                | seal (32)
 * ```
 *
 * The content is `length (4) | JSON | the file`; the JSON says which notification
 * of the backup the file belongs to and what it is. With a password the content is
 * AES-256-CBC and the seal an HMAC-SHA256, both with keys of their own, made of
 * the backup's MAC key and its IV. The seal also covers which file it is in the
 * row. So one that was changed, moved, or taken from another backup with the same
 * password is refused, and the missing end tells a file that was cut short.
 * Without a password nothing is secret, and the seal is a plain SHA-256.
 *
 * No file is ever in memory as a whole, neither here nor when it is read back.
 */
object MediaBackup {
    private const val TAG = "MediaBackup"
    private const val IV = 16
    private const val SEAL = 32

    /** Longer than any JSON written here; what says it is longer is broken. */
    private const val MAX_HEAD = 64 * 1024

    /** Left free on the phone, which does badly without. */
    private const val SPARE_BYTES = 100L * 1024 * 1024

    /** Where a file is until its seal turned out right (see ExportCleanup). */
    const val FOLDER = "restore"

    private val photoEnding = Regex("""(-cutout)?\.(jpg|png|webp|gif)$""")
    private val fileEnding = Regex("""\.[A-Za-z0-9]{1,8}$""")

    /** One photo or file, and which notification of the backup it is of, from 0. */
    class Entry(val row: Int, val file: File, val isPhoto: Boolean, val type: String?, val name: String?) {
        fun toJson(): ByteArray = JSONObject()
            .put("row", row).put("photo", isPhoto).put("type", type).put("name", name)
            .put("ending", (if (isPhoto) photoEnding else fileEnding).find(file.name)?.value).toString().toByteArray()
    }

    /** What is kept with [row], as far as it is still there. */
    fun of(row: NotificationEntity, index: Int): List<Entry> = listOfNotNull(
        row.imagePath?.let { Entry(index, File(it), true, null, row.attachmentName.takeIf { row.attachmentPath == null }) },
        row.attachmentPath?.let { Entry(index, File(it), false, row.attachmentType, row.attachmentName) },
    ).filter { it.file.length() > 0 }

    /** How the files of one backup are locked and sealed: [keys] and [iv] are those of its text, null without a password. */
    class Lock(keys: BackupWriter.Keys?, iv: ByteArray?) {
        private val aes = keys?.let { derive(it, "files", iv!!) }
        private val mac = keys?.let { derive(it, "seals", iv!!) }

        private fun derive(keys: BackupWriter.Keys, use: String, iv: ByteArray): ByteArray =
            Mac.getInstance("HmacSHA256").apply { init(keys.mac) }.run {
                update("$use:".toByteArray())
                doFinal(iv)
            }

        fun cipher(mode: Int, iv: ByteArray): Cipher? =
            aes?.let { Cipher.getInstance("AES/CBC/PKCS5Padding").apply { init(mode, SecretKeySpec(it, "AES"), IvParameterSpec(iv)) } }

        /** How long [plain] bytes are once locked. */
        fun lengthOf(plain: Long): Long = if (aes == null) plain else (plain / 16 + 1) * 16

        fun seal(position: Long, iv: ByteArray, length: Long): Seal =
            Seal(mac?.let { key -> Mac.getInstance("HmacSHA256").apply { init(SecretKeySpec(key, "HmacSHA256")) } }).apply {
                val head = ByteBuffer.allocate(8 + IV + 8).putLong(position).put(iv).putLong(length).array()
                add(head, head.size)
            }
    }

    class Seal(private val mac: Mac?) {
        private val sha = if (mac == null) MessageDigest.getInstance("SHA-256") else null

        fun add(bytes: ByteArray, length: Int) {
            mac?.update(bytes, 0, length)
            sha?.update(bytes, 0, length)
        }

        fun finish(): ByteArray = mac?.doFinal() ?: sha!!.digest()
    }

    /** Writes [entries] behind the text of a backup. [out] stays open. */
    fun write(entries: List<Entry>, lock: Lock, out: OutputStream) {
        out.write('\n'.code)
        var position = 0L
        for (entry in entries) if (write(entry, lock, position, out)) position++
        val iv = BackupWriter.random(IV)
        out.write(iv)
        out.write(ByteArray(8))
        out.write(lock.seal(position, iv, 0).finish())
        out.flush()
    }

    private fun write(entry: Entry, lock: Lock, position: Long, out: OutputStream): Boolean {
        // Deleted since the list was made: then it is not in the backup.
        val input = try {
            entry.file.inputStream()
        } catch (e: IOException) {
            return false
        }
        input.use {
            val size = it.channel.size()
            val json = entry.toJson()
            val head = ByteBuffer.allocate(4 + json.size).putInt(json.size).put(json).array()
            val iv = BackupWriter.random(IV)
            val length = lock.lengthOf(head.size + size)
            val seal = lock.seal(position, iv, length)
            val cipher = lock.cipher(Cipher.ENCRYPT_MODE, iv)
            fun put(bytes: ByteArray?) {
                if (bytes == null) return
                out.write(bytes)
                seal.add(bytes, bytes.size)
            }
            out.write(iv)
            out.write(ByteBuffer.allocate(8).putLong(length).array())
            put(if (cipher == null) head else cipher.update(head))
            val buffer = ByteArray(BUFFER)
            var left = size
            while (left > 0) {
                val read = it.read(buffer, 0, minOf(left, BUFFER.toLong()).toInt())
                if (read < 0) throw EOFException("A file became shorter while it was read")
                left -= read
                if (cipher != null) put(cipher.update(buffer, 0, read)) else {
                    out.write(buffer, 0, read)
                    seal.add(buffer, read)
                }
            }
            put(cipher?.doFinal())
            out.write(seal.finish())
        }
        return true
    }

    /** @property added files that are in the archive now. @property known files whose notification had its own already. */
    class Result(val added: Int, val known: Int)

    /**
     * Puts the files of [backup] with their notifications: [rows] has the row in
     * this archive of each notification of the backup. A file that is broken is
     * left out, and the others still come. Returns what came; the text of the
     * backup says how many there should be.
     */
    suspend fun restore(context: Context, backup: File, password: String?, rows: LongArray): Result {
        val dao = AppDatabase.getDatabase(context).notificationDao()
        val folder = File(context.cacheDir, FOLDER).apply { mkdirs() }
        var added = 0
        var known = 0
        DataInputStream(BufferedInputStream(backup.inputStream(), BUFFER)).use { input ->
            val lock = lockOf(input, password) ?: return Result(0, 0)
            var position = 0L
            while (true) {
                val iv = ByteArray(IV)
                val length = try {
                    input.readFully(iv)
                    input.readLong()
                } catch (e: EOFException) {
                    Log.w(TAG, "The backup ends early")
                    break
                }
                // The end, or nothing that was written here.
                if (length <= 0 || length > FileStore.MAX_BYTES + MAX_HEAD + 32) break
                if (folder.usableSpace < length + SPARE_BYTES) {
                    Log.w(TAG, "No room for the rest")
                    break
                }
                val part = File(folder, UUID.randomUUID().toString())
                try {
                    val meta = read(input, lock, position, iv, length, part)
                    if (meta != null) when (attach(context, dao, meta, part, rows)) {
                        true -> added++
                        false -> known++
                        null -> {}
                    }
                } catch (e: EOFException) {
                    Log.w(TAG, "The backup ends in the middle of a file")
                    break
                } finally {
                    part.delete()
                }
                position++
            }
        }
        if (added > 0) KeptFiles.makeRoom(context)
        return Result(added, known)
    }

    /** Reads past the text of the backup, and makes the lock its files have. Null when there are none, or no password. */
    private fun lockOf(input: InputStream, password: String?): Lock? {
        val start = StringBuilder()
        val buffer = ByteArray(BUFFER)
        // The stream is buffered, so its mark can lead back to right after the line.
        while (true) {
            input.mark(BUFFER)
            val read = input.read(buffer)
            if (read < 0) return null
            val end = (0 until read).firstOrNull { buffer[it] == '\n'.code.toByte() }
            if (start.length < 200) start.append(String(buffer, 0, minOf(end ?: read, 200), Charsets.ISO_8859_1))
            if (end == null) continue
            input.reset()
            var skip = end + 1L
            while (skip > 0) skip -= input.skip(skip)
            break
        }
        if (start.startsWith("NKPLAIN1:")) return Lock(null, null)
        val parts = start.split(":")
        if (parts[0] !in BackupWriter.headers || parts.size < 5 || password.isNullOrEmpty()) return null
        val iterations = parts[1].toIntOrNull()?.takeIf { it in 1..1_000_000 } ?: return null
        return Lock(BackupWriter.deriveKeys(password, BackupWriter.decode(parts[2]), iterations), BackupWriter.decode(parts[3]))
    }

    /** Reads one file into [part], and what is said of it. Null when its seal is not right. */
    private fun read(input: DataInputStream, lock: Lock, position: Long, iv: ByteArray, length: Long, part: File): JSONObject? {
        val seal = lock.seal(position, iv, length)
        val cipher = lock.cipher(Cipher.DECRYPT_MODE, iv)
        val splitter = Splitter(part)
        var broken = false
        splitter.use {
            val buffer = ByteArray(BUFFER)
            var left = length
            while (left > 0) {
                val read = input.read(buffer, 0, minOf(left, BUFFER.toLong()).toInt())
                if (read < 0) throw EOFException()
                left -= read
                seal.add(buffer, read)
                if (broken) continue
                // Read to its end all the same: the next one comes after it.
                broken = runCatching {
                    if (cipher == null) it.put(buffer, read) else cipher.update(buffer, 0, read)?.let { bytes -> it.put(bytes, bytes.size) }
                }.isFailure
            }
            if (!broken && cipher != null) broken = runCatching { cipher.doFinal().let { bytes -> it.put(bytes, bytes.size) } }.isFailure
        }
        val written = ByteArray(SEAL).also(input::readFully)
        if (!MessageDigest.isEqual(written, seal.finish()) || broken) {
            Log.w(TAG, "File $position is not as it was written")
            return null
        }
        return splitter.head?.let { runCatching { JSONObject(String(it)) }.getOrNull() }
    }

    /** Takes the JSON off the front, and writes the rest to [file]. */
    private class Splitter(file: File) : AutoCloseable {
        private val out = file.outputStream()
        private val size = ByteBuffer.allocate(4)
        private var json: ByteBuffer? = null
        val head: ByteArray? get() = json?.takeIf { !it.hasRemaining() }?.array()

        fun put(bytes: ByteArray, length: Int) {
            var at = 0
            while (at < length && size.hasRemaining()) size.put(bytes[at++])
            if (size.hasRemaining()) return
            val json = json ?: ByteBuffer.allocate(size.getInt(0).also { if (it !in 1..MAX_HEAD) throw IOException("Not a file of a backup") })
                .also { json = it }
            val part = minOf(length - at, json.remaining())
            json.put(bytes, at, part)
            at += part
            if (at < length) out.write(bytes, at, length - at)
        }

        override fun close() = out.close()
    }

    /** True when it is with its notification now, false when that has one already, null when there is no place for it. */
    private suspend fun attach(context: Context, dao: NotificationDao, meta: JSONObject, part: File, rows: LongArray): Boolean? {
        val row = rows.getOrNull(meta.optInt("row", -1)) ?: return null
        val isPhoto = meta.optBoolean("photo")
        val name = meta.optString("name").ifEmpty { null }
        // It becomes part of a file's name, so nothing else will do.
        val ending = meta.optString("ending").takeIf { (if (isPhoto) photoEnding else fileEnding).matchEntire(it) != null }
            ?: if (isPhoto) return null else ".bin"
        val folder = File(context.filesDir, if (isPhoto) NotificationImageStore.DIR_NAME else FileStore.DIR_NAME).apply { mkdirs() }
        val kept = File(folder, "${UUID.randomUUID()}$ending")
        if (!part.renameTo(kept)) part.copyTo(kept)
        val attached = if (isPhoto) dao.attachImage(row, kept.path)
        else dao.attachFile(row, kept.path, meta.optString("type").ifEmpty { "application/octet-stream" }, name)
        if (attached == 0) {
            kept.delete()
            return false
        }
        if (isPhoto && name != null) dao.nameFile(row, name)
        return true
    }

    private const val BUFFER = 64 * 1024
}
