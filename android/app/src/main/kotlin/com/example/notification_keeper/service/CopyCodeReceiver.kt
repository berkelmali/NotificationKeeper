package com.example.notification_keeper.service

import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.PersistableBundle
import android.widget.Toast
import com.example.notification_keeper.app.R

/**
 * The "Copy code" button on a code alert: puts the code on the clipboard and
 * clears the alert, so the code can be pasted without opening this app.
 *
 * The clip is marked sensitive, so Android 13+ does not show the digits in its
 * clipboard preview (and keyboards that honour the flag keep them out of their
 * suggestions). Not exported: only the alert's own PendingIntent reaches it.
 */
class CopyCodeReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val code = intent.getStringExtra(EXTRA_CODE)?.takeIf { it.isNotBlank() } ?: return
        val clipboard = context.getSystemService(ClipboardManager::class.java) ?: return

        val clip = ClipData.newPlainText(context.getString(R.string.alert_code_title), code)
        clip.description.extras = PersistableBundle().apply {
            putBoolean(
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) ClipDescription.EXTRA_IS_SENSITIVE
                else "android.content.extra.IS_SENSITIVE",
                true
            )
        }
        clipboard.setPrimaryClip(clip)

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
