package com.example.notification_keeper.backup

import android.content.Context
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.AppPreferenceEntity
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.service.HiddenApps
import kotlinx.coroutines.runBlocking
import org.json.JSONObject
import org.junit.After
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.io.OutputStream
import java.util.zip.GZIPInputStream
import javax.crypto.Cipher
import javax.crypto.Mac
import javax.crypto.spec.IvParameterSpec

/**
 * The backup that is written without the app being open. Whether the app can
 * restore it is checked on the other side, with the very file that is compared
 * here (test/fixtures/auto_backup.nkbackup).
 */
@RunWith(RobolectricTestRunner::class)
class AutoBackupTest {
    private val context: Context = RuntimeEnvironment.getApplication()

    @After
    fun stop() = AppDatabase.forget()

    private fun fill(count: Int) = runBlocking {
        val db = AppDatabase.getDatabase(context)
        repeat(count) {
            db.notificationDao().insert(
                NotificationEntity(
                    packageName = "com.whatsapp", title = "Ayşe", content = "Mesaj $it 🙂 \"tırnak\"", subText = null,
                    timestamp = T0 + it, category = "msg", groupKey = null, isGroupSummary = false,
                    messagingUser = "Ayşe", isStarred = it == 0, tags = if (it == 0) "iş" else null,
                    recalledAt = if (it == 1) T0 + 5_000 else null, isOwn = it == 2,
                )
            )
        }
        db.appPreferenceDao().insert(AppPreferenceEntity("com.whatsapp", true))
        db.appPreferenceDao().insert(AppPreferenceEntity("com.example.off", false))
        context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE).edit()
            .putStringSet("priority_keywords", setOf("kargo", "acil")).putInt("retention_days", 90)
            .putString("rules", """[{"id":"1","name":"Kargo","on":true,"apps":[],"words":["kargo"],"action":"star","tag":"kargo"}]""")
            .putString("digest_times", "540,1080").commit()
        context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE).edit()
            .putBoolean("flutter.quietHoursEnabled", true).putLong("flutter.quietHoursStartHour", 23L)
            .putString("flutter.chatBook", """{"pinned":["com.whatsapp\u0000Ayşe"]}""").commit()
    }

    private fun written(keys: BackupWriter.Keys): String = runBlocking {
        ByteArrayOutputStream().also { BackupWriter.write(context, keys, it, now = T0, iv = ByteArray(16) { 7 }) }.toString("UTF-8")
    }

    private fun read(file: String, keys: BackupWriter.Keys): JSONObject {
        val signed = file.substringBeforeLast(':')
        val mac = Mac.getInstance("HmacSHA256").apply { init(keys.mac) }.doFinal(signed.toByteArray())
        assertArrayEquals(mac, BackupWriter.decode(file.substringAfterLast(':')))
        val (kind, _, _, iv, text) = signed.split(":")
        return Cipher.getInstance("AES/CBC/PKCS5Padding").run {
            init(Cipher.DECRYPT_MODE, keys.aes, IvParameterSpec(BackupWriter.decode(iv)))
            val plain = doFinal(BackupWriter.decode(text)).inputStream()
            JSONObject((if (kind == "NKENC4") GZIPInputStream(plain) else plain).reader().readText())
        }
    }

    @Test
    fun `the keys are PBKDF2's`() {
        // RFC 7914, section 11: the first test of PBKDF2-HMAC-SHA256.
        val keys = JSONObject(BackupWriter.deriveKeys("passwd", "salt".toByteArray(), 1).toJson()).getString("keys")
        assertEquals(
            "55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc" +
                "49ca9cccf179b645991664b39d77ef317c71b845b1e30bd509112041d3a19783",
            BackupWriter.decode(keys).joinToString("") { "%02x".format(it) },
        )
    }

    @Test
    fun `everything in the archive is in it, more than one page as well`() {
        fill(1_203)
        val keys = BackupWriter.deriveKeys("parola", iterations = 10)
        val backup = read(written(keys), BackupWriter.Keys.fromJson(keys.toJson()))
        val rows = backup.getJSONArray("notifications")
        assertEquals(1_203, rows.length())
        assertEquals("Mesaj 1202 🙂 \"tırnak\"", rows.getJSONObject(1_202).getString("content"))
        assertEquals("[\"com.whatsapp\"]", backup.getJSONArray("monitoredPackageNames").toString())
        assertEquals(23 * 60, backup.getJSONObject("settings").getInt("quietHoursStart"))
    }

    @Test
    fun `it says which phone a notification came from`() {
        fill(1)
        runBlocking {
            val dao = AppDatabase.getDatabase(context).notificationDao()
            dao.insert(dao.getAll().single().copy(id = 0, sourceDevice = "Evdeki Cihaz"))
        }
        val keys = BackupWriter.deriveKeys("parola", iterations = 10)
        val rows = read(written(keys), keys).getJSONArray("notifications")
        assertEquals(listOf("", "Evdeki Cihaz"), List(2) { rows.getJSONObject(it).optString("sourceDevice") })
    }

    @Test
    fun `it says which apps are hidden, if there are any`() {
        fill(1)
        val keys = BackupWriter.deriveKeys("parola", iterations = 10)
        assertFalse(read(written(keys), keys).has("hiddenApps"))
        HiddenApps.set(context, listOf("com.whatsapp", "com.example.bank"))
        assertEquals("[\"com.example.bank\",\"com.whatsapp\"]", read(written(keys), keys).getJSONArray("hiddenApps").toString())
    }

    @Test
    fun `it says what was chosen for single apps, and for screenshots`() {
        fill(1)
        val keys = BackupWriter.deriveKeys("parola", iterations = 10)
        assertFalse(read(written(keys), keys).has("appChoices"))
        runBlocking {
            val dao = AppDatabase.getDatabase(context).appPreferenceDao()
            dao.setTitleOnly("com.example.bank", true)
            dao.setRetention("com.example.bank", 7)
            dao.setRetention("com.whatsapp", 0)
        }
        context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE).edit().putBoolean("block_screenshots", true).commit()
        val backup = read(written(keys), keys)
        val choices = backup.getJSONObject("appChoices")
        assertEquals(2, choices.length())
        assertEquals(7, choices.getJSONObject("com.example.bank").getInt("retentionDays"))
        assertTrue(choices.getJSONObject("com.example.bank").getBoolean("titleOnly"))
        assertEquals("{\"retentionDays\":0}", choices.getJSONObject("com.whatsapp").toString())
        assertTrue(backup.getJSONObject("settings").getBoolean("blockScreenshots"))
    }

    @Test
    fun `the file is the one the app is tested to restore`() {
        fill(3)
        val keys = BackupWriter.deriveKeys("parola", ByteArray(16) { it.toByte() }, 1_000)
        val file = written(keys)
        val known = File("../../test/fixtures/auto_backup.nkbackup")
        if (System.getenv("WRITE_FIXTURES") != null) known.apply { parentFile!!.mkdirs() }.writeText(file)
        // The time is written as the phone's clock shows it, wherever that is.
        fun content(text: String) = read(text, keys).apply { remove("exportedAt") }.toString()
        assertEquals(content(known.readText()), content(file))
    }

    @Test
    fun `it is a fraction of what it was before its text was compressed`() {
        fill(500)
        val keys = BackupWriter.deriveKeys("parola", iterations = 10)
        val file = written(keys)
        val before = read(file, keys).toString().toByteArray().size * 4 / 3
        assertTrue("${file.length} of $before", file.length * 5 < before)
    }

    private class Folder(vararg names: String) : BackupFolder {
        val files = names.associateWithTo(LinkedHashMap()) { ByteArrayOutputStream() }
        override fun create(name: String) = name.also { files[it] = ByteArrayOutputStream() }
        override fun open(file: String): OutputStream = files[file]!!
        override fun delete(file: String) {
            files.remove(file)
        }

        override fun files() = files.keys.map { it to it }
    }

    @Test
    fun `the last ones are kept, and nothing else in the folder is touched`() = runBlocking {
        val old = (1..7).map { "notification_keeper_auto_2026-01-0${it}_00-00-00_ab12.nkbackup" }
        // From another phone, or from before the app was installed again.
        val other = "notification_keeper_auto_2025-01-01_00-00-00_ffff.nkbackup"
        val folder = Folder("notes.txt", "notification_keeper_backup_1.nkbackup", other, *old.toTypedArray())
        assertEquals(3L, AutoBackup.write(folder, "ab12", T0) { it.write(byteArrayOf(1, 2, 3)) })
        val own = folder.files.keys.filter { "ab12" in it }
        assertEquals(AutoBackup.KEEP, own.size)
        assertTrue(own.containsAll(old.takeLast(AutoBackup.KEEP - 1)))
        assertTrue(folder.files.keys.containsAll(listOf("notes.txt", "notification_keeper_backup_1.nkbackup", other)))
    }

    @Test
    fun `the new one stays when the clock was ahead for the others`() = runBlocking {
        val ahead = (1..5).map { "notification_keeper_auto_2099-01-0${it}_00-00-00_ab12.nkbackup" }
        val folder = Folder(*ahead.toTypedArray())
        AutoBackup.write(folder, "ab12", T0) { it.write(1) }
        assertEquals(AutoBackup.KEEP, folder.files.size)
        assertTrue(folder.files.keys.any { "2099" !in it })
    }

    @Test
    fun `half a backup does not stay, nor cost an older one`() = runBlocking {
        val old = (1..5).map { "notification_keeper_auto_2026-01-0${it}_00-00-00_ab12.nkbackup" }
        val folder = Folder(*old.toTypedArray())
        try {
            AutoBackup.write(folder, "ab12", T0) {
                it.write(1)
                throw IOException("full")
            }
            fail()
        } catch (e: IOException) {
            assertEquals(old, folder.files.keys.toList())
        }
    }

    private companion object {
        const val T0 = 1_800_000_000_000L
    }
}
