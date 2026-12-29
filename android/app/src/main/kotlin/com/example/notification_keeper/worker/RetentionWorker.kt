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

            val prefs = applicationContext.getSharedPreferences("notification_keeper_prefs", Context.MODE_PRIVATE)
            // 0 = "keep forever" (retention disabled)
            val retentionDays = prefs.getInt("retention_days", 0)
            if (retentionDays <= 0) {
                return Result.success()
            }

            val cutoffTimestamp = System.currentTimeMillis() - TimeUnit.DAYS.toMillis(retentionDays.toLong())
            val db = AppDatabase.getDatabase(applicationContext)

            // Their photos and files go with them, or they would pile up forever.
            db.notificationDao().getOlderThanWithFiles(cutoffTimestamp).forEach(KeptFiles::delete)

            // What is gone from the archive must not stay on the home screen, nor
            // in a list somebody has open.
            if (db.notificationDao().deleteOlderThan(cutoffTimestamp) > 0) {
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
    }
}
