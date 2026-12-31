package com.example.notification_keeper.worker

import android.content.Context
import androidx.work.CoroutineWorker
import androidx.work.WorkerParameters
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.media.KeptFiles
import com.example.notification_keeper.service.NotificationEvents
import com.example.notification_keeper.widget.NotificationWidgetProvider
import java.util.concurrent.TimeUnit

/**
 * Merged from base.apk (com.example.fluter): "BurnerWorker" / "Data Hygiene" feature.
 *
 * Runs roughly once every 24 hours (see MainActivity's WorkManager scheduling) and
 * automatically deletes notifications older than the user's configured retention window,
 * so the local archive doesn't grow unbounded. Unlike base.apk's raw-SQL version, this
 * reuses the existing Room DAO so it stays in sync with the rest of the app's data layer.
 */
class RetentionWorker(appContext: Context, workerParams: WorkerParameters) :
    CoroutineWorker(appContext, workerParams) {

    override suspend fun doWork(): Result {
        return try {
            // Whatever the cleanup is set to: these were never meant to stay.
            ExportCleanup.run(applicationContext.cacheDir, System.currentTimeMillis())

            // What is gone from the archive must not stay on the home screen, nor
            // in a list somebody has open.
            if (cleanUp(applicationContext, System.currentTimeMillis()) > 0) {
                AppDatabase.emptyLog(applicationContext)
                NotificationEvents.emit(NotificationEvents.UPDATED)
                NotificationWidgetProvider.requestUpdate(applicationContext)
            }

            Result.success()
        } catch (e: Exception) {
            Result.failure()
        }
    }

    companion object {
        const val WORK_NAME = "RetentionRoutine"

        /**
         * Deletes what was kept for as long as the user wants it, and returns how
         * many that were. An app's own time comes before the one for all apps,
         * also where that one is off.
         */
        internal suspend fun cleanUp(context: Context, now: Long): Int {
            val db = AppDatabase.getDatabase(context)
            val dao = db.notificationDao()
            fun cutoff(days: Int) = now - TimeUnit.DAYS.toMillis(days.toLong())

            val own = db.appPreferenceDao().getAll().mapNotNull { app -> app.retentionDays?.let { app.packageName to it } }.toMap()
            var gone = 0
            // Their photos and files go with them, or they would pile up forever.
            for ((app, days) in own) {
                if (days <= 0) continue
                dao.getOlderThanWithFilesOf(app, cutoff(days)).forEach(KeptFiles::delete)
                gone += dao.deleteOlderThanOf(app, cutoff(days))
            }
            // 0 = "keep forever" (retention disabled)
            val days = context.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE).getInt("retention_days", 0)
            if (days > 0) {
                val others = own.keys.toList()
                dao.getOlderThanWithFilesExcept(others, cutoff(days)).forEach(KeptFiles::delete)
                gone += dao.deleteOlderThanExcept(others, cutoff(days))
            }
            return gone
        }
    }
}
