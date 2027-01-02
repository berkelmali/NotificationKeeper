package com.example.notification_keeper.backup

import android.content.Context
import android.util.Base64
import android.util.Base64OutputStream
import android.util.JsonWriter
import com.example.notification_keeper.data.AppChoices
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.rules.Planner
import com.example.notification_keeper.app.ScreenGuard
import com.example.notification_keeper.service.HiddenApps
import org.json.JSONArray
import org.json.JSONObject
import java.io.FilterOutputStream
import java.io.OutputStream
import java.security.SecureRandom
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.zip.GZIPOutputStream
import javax.crypto.Cipher
import javax.crypto.CipherOutputStream
import javax.crypto.Mac
import javax.crypto.spec.IvParameterSpec
import javax.crypto.spec.SecretKeySpec

/**
 * Writes the archive as the app's own encrypted backup file, without the app
 * being open. BackupService (Dart) describes the format, and restores what is
 * written here like any other backup.
 *
 * Everything goes straight through to the file, so a large archive takes no more
 * memory than a small one.
 */
object BackupWriter {
    private const val HEADER = "NKENC4"

    /** Those with the keys, and in the same places, of the one written here: the other did not compress its text. */
    val headers = setOf(HEADER, "NKENC3")
    private const val PLAIN_HEADER = "NKPLAIN1"
    const val ITERATIONS = 120_000
    private const val PAGE = 500

    /** What a password becomes. The password itself is not in it, and cannot be got back from it. */
    class Keys(val salt: ByteArray, val iterations: Int, private val bytes: ByteArray) {
        val aes get() = SecretKeySpec(bytes, 0, 32, "AES")
        val mac get() = SecretKeySpec(bytes, 32, 32, "HmacSHA256")

        fun toJson(): String = JSONObject()
            .put("salt", encode(salt)).put("iterations", iterations).put("keys", encode(bytes)).toString()

        companion object {
            fun fromJson(json: String): Keys = JSONObject(json).let {
                Keys(decode(it.getString("salt")), it.getInt("iterations"), decode(it.getString("keys")))
            }
        }
    }

    fun random(length: Int): ByteArray = ByteArray(length).also { SecureRandom().nextBytes(it) }

    /**
     * PBKDF2-HMAC-SHA256, as in BackupService. By hand: Android has it from
     * version 8 on only.
     */
    fun deriveKeys(password: String, salt: ByteArray = random(16), iterations: Int = ITERATIONS): Keys {
        val mac = Mac.getInstance("HmacSHA256").apply { init(SecretKeySpec(password.toByteArray(), "HmacSHA256")) }
        val bytes = ByteArray(64)
        for (block in 1..2) {
            mac.update(salt)
            var round = mac.doFinal(byteArrayOf(0, 0, 0, block.toByte()))
            val sum = round.copyOf()
            repeat(iterations - 1) {
                round = mac.doFinal(round)
                for (i in sum.indices) sum[i] = (sum[i].toInt() xor round[i].toInt()).toByte()
            }
            sum.copyInto(bytes, (block - 1) * 32)
        }
        return Keys(salt, iterations, bytes)
    }

    /**
     * Writes the whole archive to [out], which stays open; [withFiles] with its
     * photos and files behind it (see [MediaBackup]). Without [keys] it is not
     * encrypted. Returns how many notifications are in it.
     */
    suspend fun write(
        context: Context, keys: Keys?, out: OutputStream, now: Long = System.currentTimeMillis(), iv: ByteArray = random(16),
        withFiles: Boolean = false,
    ): Int {
        val files = if (withFiles) mutableListOf<MediaBackup.Entry>() else null
        val count = if (keys == null) {
            out.write("$PLAIN_HEADER:".toByteArray())
            val writer = out.bufferedWriter()
            // Not closed: that would close [out] as well.
            writeArchive(context, JsonWriter(writer), now, files).also { writer.flush() }
        } else writeLocked(context, keys, out, now, iv, files)
        // The newest first: they are what matters if the phone it goes to has no room for all.
        if (files != null) MediaBackup.write(files.asReversed(), MediaBackup.Lock(keys, iv), out)
        return count
    }

    private suspend fun writeLocked(
        context: Context, keys: Keys, out: OutputStream, now: Long, iv: ByteArray, files: MutableList<MediaBackup.Entry>?,
    ): Int {
        val signed = Signed(out, Mac.getInstance("HmacSHA256").apply { init(keys.mac) })
        signed.write("$HEADER:${keys.iterations}:${encode(keys.salt)}:${encode(iv)}:".toByteArray())
        val cipher = Cipher.getInstance("AES/CBC/PKCS5Padding").apply { init(Cipher.ENCRYPT_MODE, keys.aes, IvParameterSpec(iv)) }
        val text = Base64OutputStream(signed, Base64.NO_WRAP or Base64.NO_CLOSE)
        val count: Int
        // Closing these writes the last block, and leaves [out] open.
        // Compressed first: what is encrypted looks random, and random does not get smaller.
        JsonWriter(GZIPOutputStream(CipherOutputStream(text, cipher)).bufferedWriter()).use { count = writeArchive(context, it, now, files) }
        val mac = signed.finish()
        out.write(":${encode(mac)}".toByteArray())
        out.flush()
        return count
    }

    private suspend fun writeArchive(context: Context, json: JsonWriter, now: Long, files: MutableList<MediaBackup.Entry>?): Int {
        val db = AppDatabase.getDatabase(context)
        val prefs = context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE)
        json.beginObject()
        json.name("formatVersion").value(1)
        json.name("exportedAt").value(SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS", Locale.US).format(Date(now)))
        json.name("app").value("Notification Keeper")
        json.name("notifications").beginArray()
        var count = 0
        var last = 0L
        while (true) {
            val page = db.notificationDao().getPageAfter(last, PAGE)
            for (row in page) {
                write(json, row)
                files?.addAll(MediaBackup.of(row, count))
                count++
            }
            last = page.lastOrNull()?.id ?: break
        }
        json.endArray()
        if (files != null) json.name("files").value(files.size)
        json.name("monitoredPackageNames").beginArray()
        db.appPreferenceDao().getAll().filter { it.isMonitored }.forEach { json.value(it.packageName) }
        json.endArray()
        json.name("priorityKeywords").beginArray()
        prefs.getStringSet("priority_keywords", emptySet()).orEmpty().sorted().forEach { json.value(it) }
        json.endArray()
        json.name("retentionDays").value(prefs.getInt("retention_days", 0))
        for ((name, value) in Choices.of(context)) {
            json.name(name)
            write(json, value)
        }
        AppChoices.toJson(context).takeIf { it.length() > 0 }?.let {
            json.name("appChoices")
            write(json, it)
        }
        json.endObject()
        return count
    }

    private fun write(json: JsonWriter, row: NotificationEntity) {
        json.beginObject()
        json.name("packageName").value(row.packageName)
        json.name("title").value(row.title)
        json.name("content").value(row.content)
        json.name("subText").value(row.subText)
        json.name("timestamp").value(row.timestamp)
        json.name("category").value(row.category)
        json.name("groupKey").value(row.groupKey)
        json.name("isGroupSummary").value(row.isGroupSummary)
        json.name("messagingUser").value(row.messagingUser)
        json.name("isRead").value(row.isRead)
        json.name("isStarred").value(row.isStarred)
        json.name("tags").value(row.tags)
        json.name("isOtp").value(row.isOtp)
        json.name("extractedCode").value(row.extractedCode)
        json.name("isPriorityFlagged").value(row.isPriorityFlagged)
        json.name("recalledAt").value(row.recalledAt)
        json.name("codeShredded").value(row.codeShredded)
        json.name("isOwn").value(row.isOwn)
        json.name("earlierText").value(row.earlierText)
        if (row.sourceDevice != null) json.name("sourceDevice").value(row.sourceDevice)
        json.endObject()
    }

    private fun write(json: JsonWriter, value: Any?) {
        when (value) {
            null, JSONObject.NULL -> json.nullValue()
            is JSONObject -> {
                json.beginObject()
                for (key in value.keys()) write(json.name(key), value.get(key))
                json.endObject()
            }
            is JSONArray -> {
                json.beginArray()
                for (i in 0 until value.length()) write(json, value.get(i))
                json.endArray()
            }
            is Boolean -> json.value(value)
            is Number -> json.value(value)
            else -> json.value(value.toString())
        }
    }

    /** Passes everything on to [to], and adds it to the signature on the way. */
    private class Signed(to: OutputStream, private val mac: Mac) : FilterOutputStream(to) {
        override fun write(byte: Int) {
            out.write(byte)
            mac.update(byte.toByte())
        }

        override fun write(bytes: ByteArray, offset: Int, length: Int) {
            out.write(bytes, offset, length)
            mac.update(bytes, offset, length)
        }

        override fun close() = flush()

        fun finish(): ByteArray = mac.doFinal()
    }

    fun encode(bytes: ByteArray): String = Base64.encodeToString(bytes, Base64.NO_WRAP)
    fun decode(text: String): ByteArray = Base64.decode(text, Base64.NO_WRAP)
}

/**
 * What the user chose in the app. Most of it is where Flutter keeps things, in a
 * file this side can read as well.
 */
private object Choices {
    fun of(context: Context): Map<String, Any> {
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val own = context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE)
        fun flag(name: String, default: Boolean) = prefs.getBoolean("flutter.$name", default)
        // Flutter's whole numbers are Longs here.
        fun number(name: String, default: Int) = (prefs.all["flutter.$name"] as? Number)?.toInt() ?: default
        val settings = JSONObject()
            .put("quietHoursEnabled", flag("quietHoursEnabled", false))
            .put("quietHoursStart", number("quietHoursStartHour", 22) * 60 + number("quietHoursStartMinute", 0))
            .put("quietHoursEnd", number("quietHoursEndHour", 7) * 60 + number("quietHoursEndMinute", 0))
            .put("otpShredMinutes", number("otpShredMinutes", 0))
            .put("capturePhotos", flag("capturePhotos", true))
            .put("instantAlertsEnabled", flag("instantAlertsEnabled", true))
            .put("blockScreenshots", own.getBoolean(ScreenGuard.PREF, false))
        val chats = prefs.getString("flutter.chatBook", null)?.let { runCatching { JSONObject(it) }.getOrNull() }
        return buildMap {
            put("settings", settings)
            if (chats != null) put("chats", chats)
            put("rules", runCatching { JSONArray(own.getString(Planner.PREF_RULES, null)) }.getOrDefault(JSONArray()))
            put("digestTimes", JSONArray(Planner.digestTimes(context)))
            // What they sent is in it too: restored, it is to stay out of sight.
            HiddenApps.of(context).takeIf { it.isNotEmpty() }?.let { put("hiddenApps", JSONArray(it.sorted())) }
        }
    }
}
