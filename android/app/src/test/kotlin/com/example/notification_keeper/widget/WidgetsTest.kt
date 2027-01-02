package com.example.notification_keeper.widget

import android.app.Application
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.appwidget.AppWidgetProviderInfo
import android.content.ClipboardManager
import android.content.ComponentName
import android.content.Context
import android.os.Looper
import android.view.View
import android.widget.TextView
import com.example.notification_keeper.app.R
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.service.HiddenApps
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.fail
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf

/** The home screen widgets, as somebody looking at the screen sees them. */
@RunWith(RobolectricTestRunner::class)
class WidgetsTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private val manager get() = AppWidgetManager.getInstance(context)
    private val rows = listOf(R.id.widget_row_1, R.id.widget_row_2, R.id.widget_row_3, R.id.widget_row_4)

    @After
    fun stop() = AppDatabase.forget()

    private fun place(id: Int, widget: Class<out AppWidgetProvider>) {
        // Android brings an update to the widget it is for. Robolectric brings it to
        // both, and the other one would draw itself in this one's place.
        shadowOf(context as Application).registeredReceivers.map { it.broadcastReceiver }
            .filter { it is AppWidgetProvider && it.javaClass != widget }.forEach(context::unregisterReceiver)
        shadowOf(manager).addBoundWidget(id, AppWidgetProviderInfo().apply { provider = ComponentName(context, widget) })
    }

    private fun keep(title: String, text: String, app: String = "com.whatsapp", code: String? = null) = runBlocking {
        AppDatabase.getDatabase(context).notificationDao().insert(
            NotificationEntity(
                packageName = app, title = title, content = text, subText = null, timestamp = System.currentTimeMillis() - 60_000 + at++,
                category = null, groupKey = null, isGroupSummary = false, messagingUser = null, isOtp = code != null, extractedCode = code,
            )
        )
    }

    private var at = 0L

    private fun vault(on: Boolean) = context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE).edit()
        .putBoolean(NotificationWidgetProvider.PREF_VAULT_ON, on).commit()

    /** They are drawn in the background: waits until [what] is so. */
    private fun until(seen: () -> Any?, what: Any?) {
        repeat(400) {
            shadowOf(Looper.getMainLooper()).idle()
            if (runCatching(seen).getOrNull() == what) return
            Thread.sleep(25)
        }
        fail("Expected $what, but it shows ${runCatching(seen)}")
    }

    private fun shown(id: Int): View = shadowOf(manager).getViewFor(id)
    private fun texts(vararg views: Int) =
        views.map { shown(LIST).findViewById<TextView>(it) }.filter { it.visibility == View.VISIBLE }.map { it.text.toString() }

    private fun codeText() = shown(CODE).findViewById<TextView>(R.id.widget_code_text).text.toString()

    @Test
    fun `it lists the last four, without those of hidden apps`() {
        place(LIST, NotificationWidgetProvider::class.java)
        for (i in 1..5) keep("Ayşe", "Mesaj $i")
        keep("Gizli", "Kimse görmesin", app = "com.example.secret")
        HiddenApps.set(context, listOf("com.example.secret"))
        NotificationWidgetProvider.requestUpdate(context)
        until({ texts(*rows.toIntArray()) }, listOf("Ayşe: Mesaj 5", "Ayşe: Mesaj 4", "Ayşe: Mesaj 3", "Ayşe: Mesaj 2"))
        assertEquals(emptyList<String>(), texts(R.id.widget_empty_state))
    }

    @Test
    fun `behind the vault it says so, and nothing of what was there is left`() {
        place(LIST, NotificationWidgetProvider::class.java)
        keep("Ayşe", "Özel")
        NotificationWidgetProvider.requestUpdate(context)
        until({ texts(*rows.toIntArray()) }, listOf("Ayşe: Özel"))
        vault(true)
        NotificationWidgetProvider.requestUpdate(context)
        until({ texts(R.id.widget_empty_state, *rows.toIntArray()) }, listOf(context.getString(R.string.widget_locked)))
    }

    @Test
    fun `an empty archive is not an empty widget`() {
        place(LIST, NotificationWidgetProvider::class.java)
        NotificationWidgetProvider.requestUpdate(context)
        until({ texts(R.id.widget_empty_state, *rows.toIntArray()) }, listOf(context.getString(R.string.widget_empty_state)))
    }

    @Test
    fun `the code widget says that there is a code, never which, and a tap copies it`() {
        place(CODE, CodeWidgetProvider::class.java)
        CodeWidgetProvider.requestUpdate(context)
        until(::codeText, context.getString(R.string.code_none))
        keep("Banka", "Kodunuz 482913", code = "482913")
        CodeWidgetProvider.requestUpdate(context)
        until(::codeText, "••••••")
        shown(CODE).findViewById<View>(R.id.widget_code).performClick()
        val clipboard = context.getSystemService(ClipboardManager::class.java)
        until({ clipboard.primaryClip?.getItemAt(0)?.text?.toString() }, "482913")
    }

    @Test
    fun `behind the vault the code widget copies nothing`() {
        place(CODE, CodeWidgetProvider::class.java)
        keep("Banka", "Kodunuz 482913", code = "482913")
        vault(true)
        CodeWidgetProvider.requestUpdate(context)
        until(::codeText, context.getString(R.string.widget_code_locked))
        shown(CODE).findViewById<View>(R.id.widget_code).performClick()
        shadowOf(Looper.getMainLooper()).idle()
        assertFalse(context.getSystemService(ClipboardManager::class.java).hasPrimaryClip())
    }

    private companion object {
        const val LIST = 1
        const val CODE = 2
    }
}
