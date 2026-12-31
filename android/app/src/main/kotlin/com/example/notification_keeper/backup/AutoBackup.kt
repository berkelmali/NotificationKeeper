package com.example.notification_keeper.backup

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Log
import androidx.work.Constraints
import androidx.work.CoroutineWorker
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import com.example.notification_keeper.media.PickedFolder
import java.io.OutputStream
import java.security.KeyStore
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID
import java.util.concurrent.TimeUnit
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * A backup now and then, into a folder the user picked, without the app being
 * open. The app itself sends it nowhere: if that folder is one that another app
 * copies to a computer or a cloud, the backup goes along, encrypted.
 *
 * The password is not kept. What it becomes is, wrapped by a key that never
 * leaves this phone's secure hardware (see [KeyBox]).
 */
object AutoBackup {
    private const val TAG = "AutoBackup"
    private const val PREFS = "notification_keeper_prefs"
    private const val PREF_FOLDER = "auto_backup_folder"
    private const val PREF_KEYS = "auto_backup_keys"
    private const val PREF_DAYS = "auto_backup_days"
    private const val PREF_LAST = "auto_backup_last"
    private const val PREF_LAST_SIZE = "auto_backup_last_size"
    private const val PREF_FAILED = "auto_backup_failed"
    private const val PREF_ID = "auto_backup_id"
    private const val PREF_FILES = "auto_backup_files"

    private const val NAME = "notification_keeper_auto_"
    private const val EXTENSION = ".nkbackup"

    /** How many of its own are left in the folder. */
    const val KEEP = 5

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun isOn(context: Context): Boolean = prefs(context).run { contains(PREF_FOLDER) && contains(PREF_KEYS) }

    fun state(context: Context): Map<String, Any?> = prefs(context).run {
        mapOf(
            "on" to isOn(context),
            "days" to getInt(PREF_DAYS, 7),
            "folder" to getString(PREF_FOLDER, null)?.let { Uri.parse(it).lastPathSegment?.substringAfterLast(':') },
            "last" to getLong(PREF_LAST, 0).takeIf { it > 0 },
            "size" to getLong(PREF_LAST_SIZE, 0),
            "failed" to getBoolean(PREF_FAILED, false),
            "files" to getBoolean(PREF_FILES, false),
        )
    }

    /** Android's own folder picker. It would open where a folder was picked last, which can be the chat app's. */
    fun pickIntent(): Intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
        .addFlags(ACCESS or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
        .putExtra(
            DocumentsContract.EXTRA_INITIAL_URI,
            DocumentsContract.buildDocumentUri("com.android.externalstorage.documents", "primary:Documents")
        )

    /** Turns it on, with a first backup right away. Returns whether that one was written. */
    suspend fun turnOn(context: Context, folder: Uri, password: String, days: Int): Boolean {
        context.contentResolver.takePersistableUriPermission(folder, ACCESS)
        val before = prefs(context).getString(PREF_FOLDER, null)
        prefs(context).edit()
            .putString(PREF_FOLDER, folder.toString())
            .putString(PREF_KEYS, KeyBox.close(BackupWriter.deriveKeys(password).toJson()))
            .putInt(PREF_DAYS, days)
            .apply()
        if (before != null && before != folder.toString()) release(context, before)
        schedule(context)
        return run(context)
    }

    fun setDays(context: Context, days: Int) {
        prefs(context).edit().putInt(PREF_DAYS, days).apply()
        if (isOn(context)) schedule(context)
    }

    /** Whether the photos and files go along, from the next one on. */
    fun setFiles(context: Context, on: Boolean) = prefs(context).edit().putBoolean(PREF_FILES, on).apply()

    /** The backups already in the folder stay there. */
    fun turnOff(context: Context) {
        WorkManager.getInstance(context).cancelUniqueWork(AutoBackupWorker.WORK_NAME)
        val folder = prefs(context).getString(PREF_FOLDER, null)
        prefs(context).edit().remove(PREF_FOLDER).remove(PREF_KEYS).remove(PREF_FAILED).apply()
        if (folder != null) release(context, folder)
    }

    private fun release(context: Context, folder: String) {
        runCatching { context.contentResolver.releasePersistableUriPermission(Uri.parse(folder), ACCESS) }
    }

    private fun schedule(context: Context) {
        val days = prefs(context).getInt(PREF_DAYS, 7).toLong()
        WorkManager.getInstance(context).enqueueUniquePeriodicWork(
            AutoBackupWorker.WORK_NAME,
            ExistingPeriodicWorkPolicy.UPDATE,
            PeriodicWorkRequestBuilder<AutoBackupWorker>(days, TimeUnit.DAYS)
                .setInitialDelay(days, TimeUnit.DAYS)
                .setConstraints(Constraints.Builder().setRequiresBatteryNotLow(true).setRequiresStorageNotLow(true).build())
                .build()
        )
    }

    /** Writes one backup now. A folder that is gone or taken back is remembered as a failure. */
    suspend fun run(context: Context): Boolean {
        val written = try {
            val folder = prefs(context).getString(PREF_FOLDER, null) ?: return false
            val keys = KeyBox.open(prefs(context).getString(PREF_KEYS, null) ?: return false)
            write(PickedBackupFolder(context, Uri.parse(folder)), id(context), System.currentTimeMillis()) {
                BackupWriter.write(
                    context, BackupWriter.Keys.fromJson(keys), it, withFiles = prefs(context).getBoolean(PREF_FILES, false)
                )
            }
        } catch (e: Exception) {
            Log.w(TAG, "No backup", e)
            null
        }
        prefs(context).edit().apply {
            putBoolean(PREF_FAILED, written == null)
            if (written != null) putLong(PREF_LAST, System.currentTimeMillis()).putLong(PREF_LAST_SIZE, written)
        }.apply()
        return written != null
    }

    /** Tells this phone's backups from those of another one, or of the time before the app was installed again. */
    private fun id(context: Context): String = prefs(context).getString(PREF_ID, null)
        ?: UUID.randomUUID().toString().take(4).also { prefs(context).edit().putString(PREF_ID, it).apply() }

    /**
     * Writes one file with [content] into [folder] and removes the oldest above
     * [KEEP] that have the same [id]. Half a file is worse than none: it goes when writing fails, and
     * the older ones stay. Returns how large it is.
     */
    internal suspend fun write(folder: BackupFolder, id: String, now: Long, content: suspend (OutputStream) -> Unit): Long {
        val name = NAME + SimpleDateFormat("yyyy-MM-dd_HH-mm-ss", Locale.US).format(Date(now)) + "_$id" + EXTENSION
        val file = folder.create(name)
        var size = 0L
        try {
            folder.open(file).use { out ->
                val counted = object : OutputStream() {
                    override fun write(byte: Int) = out.write(byte).also { size++ }
                    override fun write(bytes: ByteArray, offset: Int, length: Int) =
                        out.write(bytes, offset, length).also { size += length }

                    override fun flush() = out.flush()
                }
                content(counted)
            }
        } catch (e: Throwable) {
            runCatching { folder.delete(file) }
            throw e
        }
        // The names sort by date. Whatever else is in the folder is not ours, and
        // the new one stays also when the clock was ahead for the others.
        folder.files().filter { it.first != file && it.second.startsWith(NAME) && it.second.endsWith("_$id$EXTENSION") }
            .sortedByDescending { it.second }.drop(KEEP - 1).forEach { runCatching { folder.delete(it.first) } }
        return size
    }

    const val ACCESS = Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
}

/** Where backups go. Files go by an id of the folder's own. */
interface BackupFolder {
    fun create(name: String): String
    fun open(file: String): OutputStream
    fun delete(file: String)

    /** Every file in it: its id and its name. */
    fun files(): List<Pair<String, String>>
}

private class PickedBackupFolder(private val context: Context, tree: Uri) : BackupFolder {
    private val folder = PickedFolder(context, tree)
    private val resolver = context.contentResolver

    override fun create(name: String): String =
        DocumentsContract.createDocument(
            resolver, folder.uri(folder.root), "application/octet-stream", name
        )?.let { DocumentsContract.getDocumentId(it) } ?: error("The folder takes no file")

    override fun open(file: String): OutputStream = resolver.openOutputStream(folder.uri(file), "w") ?: error("Not writable")

    override fun delete(file: String) {
        DocumentsContract.deleteDocument(resolver, folder.uri(file))
    }

    override fun files() = folder.children(folder.root).orEmpty().filter { !it.isFolder }.map { it.id to it.name }
}

/** Keeps a text unreadable outside this app on this phone. */
private object KeyBox {
    private const val ALIAS = "auto_backup"
    private const val CIPHER = "AES/GCM/NoPadding"

    fun close(text: String): String {
        val cipher = Cipher.getInstance(CIPHER).apply { init(Cipher.ENCRYPT_MODE, key()) }
        return "${BackupWriter.encode(cipher.iv)}:${BackupWriter.encode(cipher.doFinal(text.toByteArray()))}"
    }

    fun open(closed: String): String {
        val (iv, text) = closed.split(":").map(BackupWriter::decode)
        return Cipher.getInstance(CIPHER).run {
            init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, iv))
            String(doFinal(text))
        }
    }

    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").run {
            init(
                KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .setKeySize(256)
                    .build()
            )
            generateKey()
        }
    }
}

class AutoBackupWorker(context: Context, params: WorkerParameters) : CoroutineWorker(context, params) {
    override suspend fun doWork(): Result {
        if (!AutoBackup.isOn(applicationContext)) return Result.success()
        if (AutoBackup.run(applicationContext)) return Result.success()
        if (runAttemptCount < 3) return Result.retry()
        // Nobody notices a backup that is no longer made, so this says it.
        BackupTrouble.tell(applicationContext)
        return Result.failure()
    }

    companion object {
        const val WORK_NAME = "AutoBackup"
    }
}
