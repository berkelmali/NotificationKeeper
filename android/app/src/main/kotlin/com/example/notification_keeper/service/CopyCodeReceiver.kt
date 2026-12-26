package com.example.notification_keeper.service

import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.widget.Toast
import com.example.notification_keeper.app.R

/**
 * The "Copy code" button on a code alert: puts the code on the clipboard and
 * clears the alert, so the code can be pasted without opening this app.
 *
 * Not exported: only the alert's own PendingIntent reaches it.
 */
class CopyCodeReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val code = intent.getStringExtra(EXTRA_CODE)?.takeIf { it.isNotBlank() } ?: return
        if (!SensitiveClipboard.copy(context, context.getString(R.string.alert_code_title), code)) return

        // Android 13+ confirms a copy on its own; before that, say so here.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            Toast.makeText(context, R.string.code_copied, Toast.LENGTH_SHORT).show()
        }

        // The alert has done its job.
        context.getSystemService(NotificationManager::class.java)
            ?.cancel(intent.getIntExtra(EXTRA_NOTIFICATION_ID, 0))
    }

    companion object {
        const val EXTRA_CODE = "code"
        const val EXTRA_NOTIFICATION_ID = "notification_id"
    }
}
