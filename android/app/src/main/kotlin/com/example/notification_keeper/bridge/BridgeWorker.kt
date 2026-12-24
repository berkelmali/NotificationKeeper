package com.example.notification_keeper.bridge

import android.content.Context
import android.util.Log
import androidx.work.BackoffPolicy
import androidx.work.Constraints
import androidx.work.CoroutineWorker
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkRequest
import androidx.work.WorkerParameters
import java.util.concurrent.TimeUnit

/** The heartbeat of a pair, every quarter of an hour, and what could not be sent at once. */
class BridgeWorker(context: Context, parameters: WorkerParameters) : CoroutineWorker(context, parameters) {
    override suspend fun doWork(): Result {
        val bridge = Bridge.of(applicationContext) ?: return Result.success()
        return try {
            if (bridge.heartbeat()) Result.success() else Result.retry()
        } catch (e: BridgeServer.Unreachable) {
            Result.retry()
        } catch (e: Exception) {
            Log.w("BridgeWorker", "No heartbeat: ${e.message}")
            Result.success()
        }
    }

    companion object {
        private const val PERIODIC = "BridgeHeartbeat"
        private const val SOON = "BridgeSoon"
        private val online = Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build()

        fun schedule(context: Context) {
            WorkManager.getInstance(context).enqueueUniquePeriodicWork(
                PERIODIC, ExistingPeriodicWorkPolicy.KEEP,
                PeriodicWorkRequestBuilder<BridgeWorker>(15, TimeUnit.MINUTES).setConstraints(online).build()
            )
        }

        /** As soon as there is a connection, and again and again until it is done. */
        fun soon(context: Context) {
            WorkManager.getInstance(context).enqueueUniqueWork(
                SOON, ExistingWorkPolicy.KEEP,
                OneTimeWorkRequestBuilder<BridgeWorker>().setConstraints(online)
                    .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, WorkRequest.MIN_BACKOFF_MILLIS, TimeUnit.MILLISECONDS).build()
            )
        }

        fun cancel(context: Context) {
            WorkManager.getInstance(context).cancelUniqueWork(PERIODIC)
        }
    }
}
