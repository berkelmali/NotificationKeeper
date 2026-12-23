package com.example.notification_keeper.service

import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Context
import android.os.Build
import android.os.PersistableBundle
import com.example.notification_keeper.worker.ClipboardClearWorker

/**
 * Copies what should not be on show, such as a verification code.
 *
 * The clip is marked sensitive, so Android 13+ does not show the digits in its
 * clipboard preview, and keyboards that honour the flag keep them out of their
 * suggestions.
 */
object SensitiveClipboard {
    fun copy(context: Context, label: String, text: String): Boolean {
        val clipboard = context.getSystemService(ClipboardManager::class.java) ?: return false
        val clip = ClipData.newPlainText(label, text)
        clip.description.extras = PersistableBundle().apply {
            putBoolean(
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) ClipDescription.EXTRA_IS_SENSITIVE
                else "android.content.extra.IS_SENSITIVE",
                true
            )
        }
        clipboard.setPrimaryClip(clip)
        ClipboardClearWorker.codeCopied(context)
        return true
    }
}
