package com.example.notification_keeper.worker

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.os.Build
import androidx.work.CoroutineWorker
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.util.concurrent.TimeUnit

/**
 * Empties the clipboard a minute after a code was copied, if the user wants
 * that. Since Android 10 an app in the background cannot see what is on the
 * clipboard, only replace it: something copied in the meantime goes too, which
 * Settings says.
 */
class ClipboardClearWorker(context: Context, parameters: WorkerParameters) : CoroutineWorker(context, parameters) {

    override suspend fun doWork(): Result = withContext(Dispatchers.Main) {
        try {
            val clipboard = applicationContext.getSystemService(ClipboardManager::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) clipboard?.clearPrimaryClip()
            else clipboard?.setPrimaryClip(ClipData.newPlainText("", ""))
        } catch (e: Exception) {
            // Nothing to be done about it now.
        }
        Result.success()
    }

    companion object {
        const val PREF = "clear_clipboard"
        private const val AFTER_SECONDS = 60L

        /** A code was just copied. */
        fun codeCopied(context: Context) {
            val on = context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE).getBoolean(PREF, false)
            if (!on) return
            WorkManager.getInstance(context.applicationContext).enqueueUniqueWork(
                "ClipboardClear", ExistingWorkPolicy.REPLACE,
                OneTimeWorkRequestBuilder<ClipboardClearWorker>().setInitialDelay(AFTER_SECONDS, TimeUnit.SECONDS).build()
            )
        }
    }
}
