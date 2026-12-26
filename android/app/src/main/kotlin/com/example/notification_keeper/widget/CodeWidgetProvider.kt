package com.example.notification_keeper.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.widget.RemoteViews
import android.widget.Toast
import com.example.notification_keeper.app.R
import com.example.notification_keeper.service.LastCode
import com.example.notification_keeper.service.OpenRequest
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * A small home screen widget that copies the last verification code. It only
 * says that there is one: whoever looks at the screen does not read it.
 */
class CodeWidgetProvider : AppWidgetProvider() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != COPY) return super.onReceive(context, intent)
        inBackground {
            val copied = LastCode.copy(context)
            if (!copied || Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) withContext(Dispatchers.Main) {
                Toast.makeText(context, if (copied) R.string.code_copied else R.string.code_none, Toast.LENGTH_SHORT).show()
            }
            draw(context)
        }
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = inBackground { draw(context) }

    private fun inBackground(work: suspend () -> Unit) {
        val pending = goAsync()
        CoroutineScope(Dispatchers.IO).launch {
            try {
                work()
            } catch (e: Exception) {
                // The widget keeps what it shows.
            } finally {
                pending.finish()
            }
        }
    }

    companion object {
        private const val COPY = "copy_code"

        private fun ids(context: Context) = AppWidgetManager.getInstance(context)
            .getAppWidgetIds(ComponentName(context, CodeWidgetProvider::class.java))

        /** After a code came, was destroyed, or the vault was switched on or off. */
        fun requestUpdate(context: Context) {
            val ids = ids(context)
            if (ids.isEmpty()) return
            context.sendBroadcast(
                Intent(context, CodeWidgetProvider::class.java)
                    .setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
                    .putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
            )
        }

        private suspend fun draw(context: Context) {
            val ids = ids(context)
            if (ids.isEmpty()) return
            val locked = LastCode.isLocked(context)
            val code = LastCode.get(context)
            val views = RemoteViews(context.packageName, R.layout.widget_code)
            views.setTextViewText(
                R.id.widget_code_text,
                when {
                    locked -> context.getString(R.string.widget_code_locked)
                    code == null -> context.getString(R.string.code_none)
                    else -> "•".repeat(code.extractedCode!!.length)
                }
            )
            views.setTextViewText(
                R.id.widget_code_hint, if (code == null) "" else context.getString(R.string.widget_code_tap)
            )
            views.setOnClickPendingIntent(
                R.id.widget_code,
                if (locked) OpenRequest.pendingIntent(context, 0, null)
                else PendingIntent.getBroadcast(
                    context, 0, Intent(context, CodeWidgetProvider::class.java).setAction(COPY),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )
            AppWidgetManager.getInstance(context).updateAppWidget(ids, views)
        }
    }
}
