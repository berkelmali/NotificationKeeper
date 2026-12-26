package com.example.notification_keeper.service

import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Context
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.widget.NotificationWidgetProvider
import com.example.notification_keeper.worker.CodeShredder
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment

/** What the Quick Settings tile and the code widget copy. */
@RunWith(RobolectricTestRunner::class)
class LastCodeTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private val dao get() = AppDatabase.getDatabase(context).notificationDao()
    private val clipboard get() = context.getSystemService(ClipboardManager::class.java)

    @After
    fun stop() = AppDatabase.forget()

    private fun code(code: String, minutesAgo: Int, text: String = "Kodunuz") = runBlocking {
        dao.insert(
            NotificationEntity(
                packageName = "com.example.bank", title = "Banka", content = "$text $code", subText = null,
                timestamp = System.currentTimeMillis() - minutesAgo * 60_000L, category = null, groupKey = null,
                isGroupSummary = false, messagingUser = null, isOtp = true, extractedCode = code,
            )
        )
    }

    @Test
    fun `the latest code is copied, marked as sensitive`() = runBlocking {
        code("111111", 5)
        code("222222", 1)
        assertTrue(LastCode.copy(context))
        assertEquals("222222", clipboard.primaryClip!!.getItemAt(0).text)
        assertTrue(clipboard.primaryClipDescription!!.extras.getBoolean(ClipDescription.EXTRA_IS_SENSITIVE))
    }

    @Test
    fun `an old code is none, and with the vault on there is none either`() = runBlocking {
        code("111111", 40)
        assertFalse(LastCode.copy(context))
        code("222222", 1)
        context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE).edit()
            .putBoolean(NotificationWidgetProvider.PREF_VAULT_ON, true).commit()
        assertNull(LastCode.get(context))
        assertFalse(LastCode.copy(context))
    }

    @Test
    fun `all codes can be destroyed at once, whatever their age`() = runBlocking {
        code("111111", 1)
        code("222222", 0)
        assertEquals("what the user did not see stays", 0, CodeShredder.shredAll(context, except = dao.getAll().map { it.packageName }.toSet()))
        assertEquals(2, CodeShredder.shredAll(context))
        assertNull(LastCode.get(context))
        assertTrue(dao.getAll().none { "1111" in it.content!! || "2222" in it.content!! })
    }

    @Test
    fun `a delivery code is left for the courier, for three days`() = runBlocking {
        context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE).edit()
            .putInt(CodeShredder.PREF_KEY, 5).commit()
        code("111111", 6)
        code("4821", 24 * 60, "Gönderiniz dağıtıma çıktı. TESLİMAT KODU:")
        code("7310", 4 * 24 * 60, "Teslimat şifreniz")
        assertEquals(2, CodeShredder.shredExpired(context))
        assertEquals("4821", dao.getAll().single { !it.codeShredded }.extractedCode)
        assertEquals("unless all are to go", 1, CodeShredder.shredAll(context))
    }
}
