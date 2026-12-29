package com.example.notification_keeper.app

import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.view.WindowManager
import android.os.Bundle
import android.provider.Settings
import android.provider.Telephony
import androidx.core.app.NotificationManagerCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import com.example.notification_keeper.apps.AppCatalog
import com.example.notification_keeper.bridge.Bridge
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.AppPreferenceEntity
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.data.restore.NotificationKey
import com.example.notification_keeper.data.restore.RestoreDedup
import com.example.notification_keeper.media.KeptFiles
import com.example.notification_keeper.rules.Planner
import com.example.notification_keeper.service.EditHistory
import com.example.notification_keeper.service.HiddenApps
import com.example.notification_keeper.service.NotificationEvents
import com.example.notification_keeper.service.NotificationListener
import com.example.notification_keeper.service.OpenRequest
import com.example.notification_keeper.service.SensitiveClipboard
import com.example.notification_keeper.vault.BiometricGuard
import com.example.notification_keeper.vault.ScreenLock
import com.example.notification_keeper.widget.NotificationWidgetProvider
import com.example.notification_keeper.worker.CodeShredWorker
import com.example.notification_keeper.worker.CodeShredder
import com.example.notification_keeper.worker.ExportCleanup
import com.example.notification_keeper.worker.RetentionWorker
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import com.google.gson.Gson
import java.io.File
import java.util.Calendar
import java.util.concurrent.TimeUnit

// BUG FIX: local_auth's BiometricPrompt requires a FragmentActivity host.
// FlutterActivity does not extend FragmentActivity, so the biometric
// prompt would silently fail to appear at all under the old base class.
class MainActivity: FlutterFragmentActivity() {
    private val CHANNEL = "com.example.notification_keeper/notifications"
    // Supervised, so one call that fails cannot stop every later one.
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    /** Everything newer than 2.1, in a class of its own. */
    private val tools = ToolsChannel(this, scope)

    /** The notification an alert or a widget row was tapped for, until the app shows it. */
    private var openRequest: Long? = null

    // Merged from base.apk: schedule the automatic retention/cleanup routine once per app start.
    // ExistingPeriodicWorkPolicy.KEEP means this is a no-op if it's already scheduled.
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Not when Android brings the app back to where it was left.
        if (savedInstanceState == null) {
            openRequest = OpenRequest.take(intent)
            tools.openPlace = OpenRequest.takePlace(intent)
        }
        NotificationListener.ensureEnabled(applicationContext)

        val retentionRequest = PeriodicWorkRequestBuilder<RetentionWorker>(24, TimeUnit.HOURS)
            .setConstraints(
                Constraints.Builder()
                    .setRequiresBatteryNotLow(true)
                    .build()
            )
            .build()

        WorkManager.getInstance(this).enqueueUniquePeriodicWork(
            RetentionWorker.WORK_NAME,
            ExistingPeriodicWorkPolicy.KEEP,
            retentionRequest
        )

        // New feature B: Code Shredder. 15 minutes is WorkManager's minimum
        // periodic interval; the worker is a no-op while the feature is off.
        val shredRequest = PeriodicWorkRequestBuilder<CodeShredWorker>(15, TimeUnit.MINUTES).build()
        WorkManager.getInstance(this).enqueueUniquePeriodicWork(
            CodeShredder.WORK_NAME,
            ExistingPeriodicWorkPolicy.KEEP,
            shredRequest
        )
    }

    private var emptyingLog: Job? = null

    /** Once for however many are deleted together (see [AppDatabase.emptyLog]). */
    internal fun emptyLogSoon() {
        synchronized(this) {
            emptyingLog?.cancel()
            emptyingLog = scope.launch(Dispatchers.IO) {
                delay(500)
                AppDatabase.emptyLog(applicationContext)
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        OpenRequest.take(intent)?.let { openRequest = it }
        OpenRequest.takePlace(intent)?.let { tools.openPlace = it }
    }

    override fun onStop() {
        super.onStop()
        tools.stopPlaying()
    }

    override fun onStart() {
        super.onStart()
        // An export or a backup shared a while ago has been read by now.
        scope.launch(Dispatchers.IO) { ExportCleanup.run(cacheDir, System.currentTimeMillis()) }
    }

    override fun onResume() {
        super.onResume()
        // Back in front after a stretch in the background, where the phone may
        // have frozen or stopped the app: take what is still in the shade and
        // never reached the archive. (A listener that was dropped altogether
        // catches up as soon as it is bound again.)
        NotificationListener.catchUp()
        // What the paired phone sent, if a push did not bring it already.
        Bridge.of(applicationContext)?.let { bridge ->
            bridge.launch { if (bridge.pairing.isPaired) bridge.heartbeat() }
        }
        // A code that expired meanwhile goes now, not with the next worker, and
        // a reminder that waited for the notification permission comes now.
        scope.launch(Dispatchers.IO) {
            try {
                CodeShredder.shredExpired(applicationContext)
                Planner.run(applicationContext)
            } catch (e: Exception) {
                // Non-fatal: the periodic worker will retry.
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Live updates: the listener service pushes "the archive changed" here.
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, NotificationEvents.CHANNEL)
            .setStreamHandler(NotificationEvents.streamHandler)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ToolsChannel.NAME)
            .also { tools.channel = it }
            .setMethodCallHandler(tools)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, BridgeChannel.NAME)
            .setMethodCallHandler(BridgeChannel(this, scope))

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAllNotifications" -> {
                    scope.launch(Dispatchers.IO) {
                        try {
                            val db = AppDatabase.getDatabase(applicationContext)
                            val notifications = db.notificationDao().getAll()
                            val list = notifications.map { it.toMap() }
                            withContext(Dispatchers.Main) {
                                result.success(list)
                            }
                        } catch (e: Exception) {
                            withContext(Dispatchers.Main) {
                                result.error("DB_ERROR", e.message, null)
                            }
                        }
                    }
                }
                // The rows a live update named (see NotificationEvents). One that is gone is not among them.
                "getNotifications" -> {
                    val ids = call.argument<List<Number>>("ids").orEmpty().map { it.toLong() }
                    scope.launch(Dispatchers.IO) {
                        try {
                            val list = AppDatabase.getDatabase(applicationContext).notificationDao().getByIds(ids).map { it.toMap() }
                            withContext(Dispatchers.Main) { result.success(list) }
                        } catch (e: Exception) {
                            withContext(Dispatchers.Main) { result.error("DB_ERROR", e.message, null) }
                        }
                    }
                }
                "getNotificationsByApp" -> {
                    val packageName = call.argument<String>("packageName")
                    if (packageName != null) {
                        scope.launch(Dispatchers.IO) {
                            try {
                                val db = AppDatabase.getDatabase(applicationContext)
                                val notifications = db.notificationDao().getByApp(packageName)
                                val list = notifications.map { it.toMap() }
                                withContext(Dispatchers.Main) {
                                    result.success(list)
                                }
                            } catch (e: Exception) {
                                withContext(Dispatchers.Main) {
                                    result.error("DB_ERROR", e.message, null)
                                }
                            }
                        }
                    } else {
                        result.error("INVALID_ARGUMENT", "packageName is null", null)
                    }
                }
                "getStats" -> {
                    scope.launch(Dispatchers.IO) {
                        try {
                            val db = AppDatabase.getDatabase(applicationContext)
                            val dao = db.notificationDao()
                            
                            val hidden = HiddenApps.of(applicationContext)
                            val totalCount = dao.getCount(hidden)
                            
                            val todayCal = Calendar.getInstance().apply {
                                set(Calendar.HOUR_OF_DAY, 0)
                                set(Calendar.MINUTE, 0)
                                set(Calendar.SECOND, 0)
                                set(Calendar.MILLISECOND, 0)
                            }
                            val todayCount = dao.getTodayCount(todayCal.timeInMillis, hidden)
                            
                            val weekCal = Calendar.getInstance().apply {
                                add(Calendar.DAY_OF_YEAR, -7)
                                set(Calendar.HOUR_OF_DAY, 0)
                                set(Calendar.MINUTE, 0)
                                set(Calendar.SECOND, 0)
                                set(Calendar.MILLISECOND, 0)
                            }
                            val weekCount = dao.getWeekCount(weekCal.timeInMillis, hidden)
                            
                            val appCounts = dao.getCountByApp(hidden)
                            val appCountMap = appCounts.associate { it.packageName to it.count }
                            
                            val dailyCounts = mutableListOf<Map<String, Any>>()
                            for (i in 6 downTo 0) {
                                val dayStart = Calendar.getInstance().apply {
                                    add(Calendar.DAY_OF_YEAR, -i)
                                    set(Calendar.HOUR_OF_DAY, 0)
                                    set(Calendar.MINUTE, 0)
                                    set(Calendar.SECOND, 0)
                                    set(Calendar.MILLISECOND, 0)
                                }
                                val dayEnd = Calendar.getInstance().apply {
                                    add(Calendar.DAY_OF_YEAR, -i)
                                    set(Calendar.HOUR_OF_DAY, 23)
                                    set(Calendar.MINUTE, 59)
                                    set(Calendar.SECOND, 59)
                                    set(Calendar.MILLISECOND, 999)
                                }
                                val count = dao.countBetween(dayStart.timeInMillis, dayEnd.timeInMillis, hidden)
                                dailyCounts.add(mapOf(
                                    "date" to dayStart.timeInMillis,
                                    "count" to count
                                ))
                            }

                            val todayNotifications = dao.getTodayNotifications(todayCal.timeInMillis, hidden)
                            val hourlyCounts = mutableMapOf<Int, Int>()
                            for (hour in 0..23) {
                                hourlyCounts[hour] = 0
                            }
                            for (notif in todayNotifications) {
                                val cal = Calendar.getInstance().apply {
                                    timeInMillis = notif.timestamp
                                }
                                val hour = cal.get(Calendar.HOUR_OF_DAY)
                                hourlyCounts[hour] = (hourlyCounts[hour] ?: 0) + 1
                            }

                            // Merged from base.apk: surface OTP + priority counts in the stats payload
                            // (feeds the expanded stats dashboard - see merge changelog, feature #9)
                            val otpCount = todayNotifications.count { it.isOtp }
                            val priorityCount = todayNotifications.count { it.isPriorityFlagged }

                            // BUG FIX: the counter is stored together with the day it
                            // belongs to, but the read side ignored that day, so
                            // yesterday's number kept showing as "today" until the next
                            // Quiet Hours capture happened to overwrite it.
                            val prefs = getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
                            val storedDay = prefs.getInt("quiet_hours_skipped_day", -1)
                            val quietHoursCapturedToday =
                                if (storedDay == Calendar.getInstance().get(Calendar.DAY_OF_YEAR)) {
                                    prefs.getInt("quiet_hours_skipped_today", 0)
                                } else 0

                            // New feature A: how many messages were withdrawn today
                            val recalledTodayCount = dao.getRecalledCountSince(todayCal.timeInMillis, hidden)

                            val statsMap = mapOf(
                                "totalCount" to totalCount,
                                "todayCount" to todayCount,
                                "weekCount" to weekCount,
                                "appCounts" to appCountMap,
                                "dailyCounts" to dailyCounts,
                                "hourlyCounts" to hourlyCounts,
                                "otpCountToday" to otpCount,
                                "priorityCountToday" to priorityCount,
                                "quietHoursSkippedToday" to quietHoursCapturedToday,
                                "recalledTodayCount" to recalledTodayCount
                            )
                            
                            withContext(Dispatchers.Main) {
                                result.success(statsMap)
                            }
                        } catch (e: Exception) {
                            withContext(Dispatchers.Main) {
                                result.error("DB_ERROR", e.message, null)
                            }
                        }
                    }
                }
                "deleteNotification" -> {
                    val id = call.argument<Number>("id")?.toLong()
                    if (id != null) {
                        scope.launch(Dispatchers.IO) {
                            try {
                                val db = AppDatabase.getDatabase(applicationContext)
                                // BUG FIX: deleting a single row left its cached image
                                // file behind forever - only bulk deletes cleaned up.
                                db.notificationDao().getById(id)?.let(KeptFiles::delete)
                                db.notificationDao().deleteById(id)
                                emptyLogSoon()
                                // The widget may be showing exactly this one.
                                NotificationWidgetProvider.requestUpdate(applicationContext)
                                withContext(Dispatchers.Main) {
                                    result.success(true)
                                }
                            } catch (e: Exception) {
                                withContext(Dispatchers.Main) {
                                    result.error("DB_ERROR", e.message, null)
                                }
                            }
                        }
                    } else {
                        result.error("INVALID_ARGUMENT", "id is null", null)
                    }
                }
                "deleteOlderThan" -> {
                    val days = call.argument<Number>("days")?.toInt()
                    if (days != null) {
                        scope.launch(Dispatchers.IO) {
                            try {
                                val db = AppDatabase.getDatabase(applicationContext)
                                val cal = Calendar.getInstance().apply {
                                    add(Calendar.DAY_OF_YEAR, -days)
                                }
                                db.notificationDao().getOlderThanWithFiles(cal.timeInMillis).forEach(KeptFiles::delete)
                                db.notificationDao().deleteOlderThan(cal.timeInMillis)
                                emptyLogSoon()
                                com.example.notification_keeper.widget.NotificationWidgetProvider.requestUpdate(applicationContext)
                                withContext(Dispatchers.Main) {
                                    result.success(true)
                                }
                            } catch (e: Exception) {
                                withContext(Dispatchers.Main) {
                                    result.error("DB_ERROR", e.message, null)
                                }
                            }
                        }
                    } else {
                        result.error("INVALID_ARGUMENT", "days is null", null)
                    }
                }
                "deleteAllNotifications" -> {
                    scope.launch(Dispatchers.IO) {
                        try {
                            val db = AppDatabase.getDatabase(applicationContext)
                            db.notificationDao().deleteAll()
                            emptyLogSoon()
                            KeptFiles.deleteAll(applicationContext)
                            // All of it means the copies that were shared, too.
                            ExportCleanup.run(cacheDir, System.currentTimeMillis(), olderThanMs = 0)
                            com.example.notification_keeper.widget.NotificationWidgetProvider.requestUpdate(applicationContext)
                            withContext(Dispatchers.Main) {
                                result.success(true)
                            }
                        } catch (e: Exception) {
                            withContext(Dispatchers.Main) {
                                result.error("DB_ERROR", e.message, null)
                            }
                        }
                    }
                }
                "toggleStar" -> {
                    val id = call.argument<Number>("id")?.toLong()
                    val isStarred = call.argument<Boolean>("isStarred")
                    if (id != null && isStarred != null) {
                        scope.launch(Dispatchers.IO) {
                            try {
                                val db = AppDatabase.getDatabase(applicationContext)
                                db.notificationDao().updateStarred(id, isStarred)
                                withContext(Dispatchers.Main) {
                                    result.success(true)
                                }
                            } catch (e: Exception) {
                                withContext(Dispatchers.Main) {
                                    result.error("DB_ERROR", e.message, null)
                                }
                            }
                        }
                    } else {
                        result.error("INVALID_ARGUMENT", "id or isStarred is null", null)
                    }
                }
                "setRead" -> {
                    val ids = call.argument<List<Number>>("ids")?.map { it.toLong() }
                    val isRead = call.argument<Boolean>("isRead")
                    if (ids != null && isRead != null) {
                        scope.launch(Dispatchers.IO) {
                            try {
                                val db = AppDatabase.getDatabase(applicationContext)
                                db.notificationDao().setRead(ids, isRead)
                                withContext(Dispatchers.Main) {
                                    result.success(true)
                                }
                            } catch (e: Exception) {
                                withContext(Dispatchers.Main) {
                                    result.error("DB_ERROR", e.message, null)
                                }
                            }
                        }
                    } else {
                        result.error("INVALID_ARGUMENT", "ids or isRead is null", null)
                    }
                }
                "updateTags" -> {
                    val id = call.argument<Number>("id")?.toLong()
                    val tags = call.argument<String>("tags")
                    if (id != null) {
                        scope.launch(Dispatchers.IO) {
                            try {
                                val db = AppDatabase.getDatabase(applicationContext)
                                db.notificationDao().updateTags(id, tags)
                                withContext(Dispatchers.Main) {
                                    result.success(true)
                                }
                            } catch (e: Exception) {
                                withContext(Dispatchers.Main) {
                                    result.error("DB_ERROR", e.message, null)
                                }
                            }
                        }
                    } else {
                        result.error("INVALID_ARGUMENT", "id is null", null)
                    }
                }
                "setQuietHours" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    val startHour = call.argument<Number>("startHour")?.toInt() ?: 22
                    val startMinute = call.argument<Number>("startMinute")?.toInt() ?: 0
                    val endHour = call.argument<Number>("endHour")?.toInt() ?: 7
                    val endMinute = call.argument<Number>("endMinute")?.toInt() ?: 0

                    val prefs: SharedPreferences = getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
                    prefs.edit()
                        .putBoolean("quiet_hours_enabled", enabled)
                        .putInt("quiet_hours_start_hour", startHour)
                        .putInt("quiet_hours_start_minute", startMinute)
                        .putInt("quiet_hours_end_hour", endHour)
                        .putInt("quiet_hours_end_minute", endMinute)
                        .apply()
                    
                    result.success(true)
                }
                "exportNotifications" -> {
                    // format: "json" (default) or "csv" - see merge changelog, feature #4
                    val format = call.argument<String>("format") ?: "json"
                    scope.launch(Dispatchers.IO) {
                        try {
                            val db = AppDatabase.getDatabase(applicationContext)
                            // An export can be read by anybody: what is hidden stays out.
                            val hidden = HiddenApps.of(applicationContext)
                            val notifications = db.notificationDao().getAll().filter { it.packageName !in hidden }

                            val file: File
                            if (format == "csv") {
                                file = File(applicationContext.cacheDir, "notifications_export.csv")
                                file.bufferedWriter().use { writer ->
                                    // Excel takes a CSV for the system's old code page
                                    // unless it starts with this mark, and turns every
                                    // Turkish letter and emoji into garbage.
                                    writer.write("\uFEFF")
                                    writer.write("id,packageName,title,content,subText,timestamp,category,isOtp,extractedCode,isPriorityFlagged,tags,recalledAt,codeShredded,isOwn,earlierText\n")
                                    notifications.forEach { n ->
                                        writer.write(listOf(
                                            n.id, csvEscape(n.packageName), csvEscape(n.title), csvEscape(n.content),
                                            csvEscape(n.subText), n.timestamp, csvEscape(n.category),
                                            n.isOtp, csvEscape(n.extractedCode), n.isPriorityFlagged, csvEscape(n.tags),
                                            n.recalledAt ?: "", n.codeShredded, n.isOwn,
                                            csvEscape(n.earlierText?.replace(EditHistory.SEPARATOR, '\n'))
                                        ).joinToString(",") + "\n")
                                    }
                                }
                            } else {
                                val list = notifications.map { it.toMap() }
                                val json = Gson().toJson(list)
                                file = File(applicationContext.cacheDir, "notifications_export.json")
                                file.writeText(json)
                            }

                            withContext(Dispatchers.Main) {
                                result.success(file.absolutePath)
                            }
                        } catch (e: Exception) {
                            withContext(Dispatchers.Main) {
                                result.error("EXPORT_ERROR", e.message, null)
                            }
                        }
                    }
                }
                "getMonitoredApps" -> {
                    // App detection: by default only the apps a person thinks of as
                    // apps - launcher entries - plus anything already monitored or
                    // already in the archive. The unfiltered list (~250 packages on
                    // stock Android, led by navigation-bar overlays) is still there
                    // behind includeSystem for the rare app without a launcher icon.
                    val includeSystem = call.argument<Boolean>("includeSystem") ?: false
                    scope.launch(Dispatchers.IO) {
                        try {
                            val db = AppDatabase.getDatabase(applicationContext)
                            val catalog = AppCatalog(applicationContext)
                            val launchable = catalog.launchablePackages()
                            val countMap = db.notificationDao().getCountByApp(HiddenApps.of(applicationContext))
                                .associate { it.packageName to it.count }
                            val prefsMap = db.appPreferenceDao().getAll().associateBy { it.packageName }

                            val appList = catalog.installedApplications()
                                .filter { info ->
                                    includeSystem ||
                                        info.packageName in launchable ||
                                        prefsMap[info.packageName]?.isMonitored == true ||
                                        (countMap[info.packageName] ?: 0) > 0
                                }
                                .map { info ->
                                    val pref = prefsMap[info.packageName]
                                    mapOf(
                                        "packageName" to info.packageName,
                                        "appName" to catalog.label(info),
                                        "isMonitored" to (pref?.isMonitored ?: false),
                                        "notificationCount" to (countMap[info.packageName] ?: 0),
                                        "snoozedUntil" to pref?.snoozedUntil,
                                        "isSystem" to catalog.isSystem(info),
                                        "isLaunchable" to (info.packageName in launchable)
                                    )
                                }
                                .sortedBy { (it["appName"] as String).lowercase() }

                            withContext(Dispatchers.Main) {
                                result.success(appList)
                            }
                        } catch (e: Exception) {
                            withContext(Dispatchers.Main) {
                                result.error("PM_ERROR", e.message, null)
                            }
                        }
                    }
                }
                "getAppIdentities" -> {
                    // Real name + real icon for a batch of packages, for every place
                    // the UI shows an app (archive cards, filters, dashboard, codes).
                    val packages = call.argument<List<String>>("packages") ?: emptyList()
                    val iconSize = call.argument<Number>("iconSize")?.toInt() ?: 128
                    scope.launch(Dispatchers.IO) {
                        val catalog = AppCatalog(applicationContext)
                        val identities = packages.distinct().map { catalog.identity(it, iconSize) }
                        withContext(Dispatchers.Main) { result.success(identities) }
                    }
                }
                // Android's own notification settings for one app - the place
                // where its noise is actually turned down.
                "openAppNotificationSettings" -> {
                    // No package name: this app's own notification settings.
                    val pkg = call.argument<String>("packageName") ?: packageName
                    val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, pkg)
                    } else {
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$pkg"))
                    }
                    result.success(
                        try {
                            startActivity(intent)
                            true
                        } catch (e: Exception) {
                            false
                        }
                    )
                }
                "takeOpenRequest" -> {
                    result.success(openRequest)
                    openRequest = null
                }
                // The app a notification came from, to answer there.
                "openApp" -> {
                    val app = call.argument<String>("packageName")
                    val launch = app?.let { packageManager.getLaunchIntentForPackage(it) }
                    result.success(
                        try {
                            launch?.let {
                                NotificationListener.onAppOpened(app)
                                startActivity(it)
                            } != null
                        } catch (e: Exception) {
                            false
                        }
                    )
                }
                // Flutter's own clipboard has no way to mark a copy as sensitive.
                "copySensitive" -> {
                    val text = call.argument<String>("text")
                    result.success(
                        text != null && SensitiveClipboard.copy(this, getString(R.string.alert_code_title), text)
                    )
                }
                // The phone's own SMS app, whatever its brand - suggested at
                // first run, since that is where verification codes arrive.
                // The installed version, for Settings > About.
                "getAppVersion" -> {
                    result.success(
                        try {
                            packageManager.getPackageInfo(packageName, 0).versionName
                        } catch (e: Exception) {
                            null
                        }
                    )
                }
                "getDefaultSmsPackage" -> {
                    result.success(Telephony.Sms.getDefaultSmsPackage(this))
                }
                "setAppsMonitored" -> {
                    val packages = call.argument<List<String>>("packages")
                    val isMonitored = call.argument<Boolean>("isMonitored")
                    if (packages != null && isMonitored != null) {
                        scope.launch(Dispatchers.IO) {
                            try {
                                AppDatabase.getDatabase(applicationContext).appPreferenceDao()
                                    .setMonitored(packages, isMonitored)
                                withContext(Dispatchers.Main) {
                                    result.success(true)
                                }
                            } catch (e: Exception) {
                                withContext(Dispatchers.Main) {
                                    result.error("DB_ERROR", e.message, null)
                                }
                            }
                        }
                    } else {
                        result.error("INVALID_ARGUMENT", "packages or isMonitored is null", null)
                    }
                }
                // New feature: per-app temporary snooze (pause one app for N minutes without
                // turning off monitoring for it permanently)
                "snoozeApp" -> {
                    val packageName = call.argument<String>("packageName")
                    val minutes = call.argument<Number>("minutes")?.toLong()
                    if (packageName != null && minutes != null) {
                        scope.launch(Dispatchers.IO) {
                            try {
                                val now = System.currentTimeMillis()
                                AppDatabase.getDatabase(applicationContext).appPreferenceDao()
                                    .pause(packageName, now, until = now + minutes * 60_000L)
                                withContext(Dispatchers.Main) { result.success(true) }
                            } catch (e: Exception) {
                                withContext(Dispatchers.Main) { result.error("DB_ERROR", e.message, null) }
                            }
                        }
                    } else {
                        result.error("INVALID_ARGUMENT", "packageName or minutes is null", null)
                    }
                }
                "unsnoozeApp" -> {
                    val packageName = call.argument<String>("packageName")
                    if (packageName != null) {
                        scope.launch(Dispatchers.IO) {
                            try {
                                AppDatabase.getDatabase(applicationContext).appPreferenceDao()
                                    .resume(packageName, System.currentTimeMillis())
                                withContext(Dispatchers.Main) { result.success(true) }
                            } catch (e: Exception) {
                                withContext(Dispatchers.Main) { result.error("DB_ERROR", e.message, null) }
                            }
                        }
                    } else {
                        result.error("INVALID_ARGUMENT", "packageName is null", null)
                    }
                }
                // Access switched on, and Android actually delivering: the two
                // can differ (see NotificationListener.connected).
                "getListenerState" -> {
                    val enabled = NotificationManagerCompat.getEnabledListenerPackages(applicationContext)
                        .contains(packageName)
                    result.success(mapOf("enabled" to enabled, "connected" to NotificationListener.connected))
                }
                "requestListenerRebind" -> {
                    result.success(NotificationListener.rebind(applicationContext))
                }
                "isServiceEnabled" -> {
                    // BUG FIX: manually parsing Settings.Secure's raw string was
                    // unreliable on some devices/Android versions (reported: shows
                    // as not-enabled even right after the user enables it).
                    // NotificationManagerCompat's helper is the officially
                    // recommended, more robust way to check this.
                    val enabledPackages = NotificationManagerCompat.getEnabledListenerPackages(applicationContext)
                    result.success(enabledPackages.contains(packageName))
                }
                "openNotificationSettings" -> {
                    startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                    result.success(true)
                }
                // --- Merged from base.apk: Keyword Radar settings ---
                "updateKeywords" -> {
                    val keywords = call.argument<List<String>>("keywords") ?: emptyList()
                    val prefs = getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
                    prefs.edit().putStringSet("priority_keywords", keywords.toSet()).apply()
                    result.success(true)
                }
                "getKeywords" -> {
                    val prefs = getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
                    val keywords = prefs.getStringSet("priority_keywords", emptySet())?.toList() ?: emptyList()
                    result.success(keywords)
                }
                // --- Merged from base.apk: automatic retention / "Data Hygiene" settings ---
                "setRetentionDays" -> {
                    val days = call.argument<Number>("days")?.toInt() ?: 0
                    val prefs = getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
                    prefs.edit().putInt("retention_days", days).apply()
                    result.success(true)
                }
                "getRetentionDays" -> {
                    val prefs = getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
                    result.success(prefs.getInt("retention_days", 0))
                }
                // --- New feature #10: instant local alert on OTP/priority capture ---
                "setInstantAlertsEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: true
                    val prefs = getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
                    prefs.edit().putBoolean("instant_alerts_enabled", enabled).apply()
                    result.success(true)
                }
                "getInstantAlertsEnabled" -> {
                    val prefs = getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
                    result.success(prefs.getBoolean("instant_alerts_enabled", true))
                }
                // --- Vault: fingerprint unlock, its key, and fingerprint enrollment ---
                "biometricGuardCreate" -> {
                    scope.launch(Dispatchers.IO) {
                        val ok = BiometricGuard.create()
                        withContext(Dispatchers.Main) { result.success(ok) }
                    }
                }
                // How long the phone has been on, and which start of it this is.
                "uptime" -> {
                    result.success(
                        mapOf(
                            "start" to Settings.Global.getInt(contentResolver, Settings.Global.BOOT_COUNT, 0),
                            "on" to SystemClock.elapsedRealtime(),
                        ),
                    )
                }
                "biometricStatus" -> {
                    result.success(BiometricGuard.status(this))
                }
                "biometricUnlock" -> {
                    BiometricGuard.unlock(
                        this,
                        title = call.argument<String>("title") ?: "",
                        subtitle = call.argument<String>("subtitle"),
                        cancel = call.argument<String>("cancel") ?: "",
                    ) { outcome -> result.success(outcome) }
                }
                "confirmScreenLock" -> {
                    ScreenLock.confirm(this, call.argument<String>("title") ?: "") { outcome -> result.success(outcome) }
                }
                // The vault was switched on or off (or the app started). While
                // it is on, the app switcher's thumbnail and the home screen
                // widget show nothing of the archive. Android 13+ can hide the
                // thumbnail alone, so screenshots stay allowed there; before 13
                // the only way is FLAG_SECURE, which blocks screenshots too.
                "syncVaultState" -> {
                    val on = call.argument<Boolean>("on") ?: false
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        setRecentsScreenshotEnabled(!on)
                    } else if (on) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    val prefs = getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
                    if (prefs.getBoolean(NotificationWidgetProvider.PREF_VAULT_ON, false) != on) {
                        prefs.edit().putBoolean(NotificationWidgetProvider.PREF_VAULT_ON, on).apply()
                        if (on) HiddenApps.takeBackAlerts(applicationContext)
                        NotificationWidgetProvider.requestUpdate(applicationContext)
                    }
                    result.success(true)
                }
                "biometricGuardDelete" -> {
                    BiometricGuard.delete()
                    result.success(true)
                }
                "openBiometricEnrollment" -> {
                    result.success(BiometricGuard.openEnrollment(this))
                }
                // --- Photo vault ---
                "setCapturePhotos" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: true
                    getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE).edit()
                        .putBoolean(NotificationListener.PREF_CAPTURE_PHOTOS, enabled).apply()
                    result.success(true)
                }
                "getCapturePhotos" -> {
                    result.success(
                        getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
                            .getBoolean(NotificationListener.PREF_CAPTURE_PHOTOS, true)
                    )
                }
                "getPhotoStorageStats" -> {
                    scope.launch(Dispatchers.IO) {
                        val (count, bytes) = KeptFiles.stats(applicationContext)
                        withContext(Dispatchers.Main) {
                            result.success(mapOf("count" to count, "bytes" to bytes))
                        }
                    }
                }
                "deleteAllPhotos" -> {
                    scope.launch(Dispatchers.IO) {
                        try {
                            KeptFiles.deleteAll(applicationContext)
                            AppDatabase.getDatabase(applicationContext).notificationDao().clearAllFiles()
                            withContext(Dispatchers.Main) { result.success(true) }
                        } catch (e: Exception) {
                            withContext(Dispatchers.Main) { result.error("DB_ERROR", e.message, null) }
                        }
                    }
                }
                // --- New feature B: Code Shredder ---
                "setOtpShredMinutes" -> {
                    val minutes = call.argument<Number>("minutes")?.toInt() ?: 0
                    val prefs = getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
                    prefs.edit().putInt(CodeShredder.PREF_KEY, minutes).apply()
                    // Apply the new (possibly shorter) window immediately instead of
                    // waiting up to 15 minutes for the next worker tick.
                    scope.launch(Dispatchers.IO) {
                        val shredded = try {
                            CodeShredder.shredExpired(applicationContext)
                        } catch (e: Exception) {
                            0
                        }
                        withContext(Dispatchers.Main) { result.success(shredded) }
                    }
                }
                "getOtpShredMinutes" -> {
                    val prefs = getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
                    result.success(prefs.getInt(CodeShredder.PREF_KEY, 0))
                }
                "shredExpiredCodesNow" -> {
                    scope.launch(Dispatchers.IO) {
                        try {
                            val shredded = CodeShredder.shredExpired(applicationContext)
                            withContext(Dispatchers.Main) { result.success(shredded) }
                        } catch (e: Exception) {
                            withContext(Dispatchers.Main) {
                                result.error("SHRED_ERROR", e.message, null)
                            }
                        }
                    }
                }
                // --- New feature #1: date-range aware search ---
                "searchWithDateRange" -> {
                    val query = call.argument<String>("query") ?: ""
                    val startMillis = call.argument<Number>("start")?.toLong()
                    val endMillis = call.argument<Number>("end")?.toLong()
                    if (startMillis != null && endMillis != null) {
                        scope.launch(Dispatchers.IO) {
                            try {
                                val db = AppDatabase.getDatabase(applicationContext)
                                val results = db.notificationDao().searchWithDateRange(query, startMillis, endMillis)
                                withContext(Dispatchers.Main) {
                                    result.success(results.map { it.toMap() })
                                }
                            } catch (e: Exception) {
                                withContext(Dispatchers.Main) {
                                    result.error("DB_ERROR", e.message, null)
                                }
                            }
                        }
                    } else {
                        result.error("INVALID_ARGUMENT", "start or end is null", null)
                    }
                }
                // --- New feature: restore notifications from a backup file ---
                "restoreNotifications" -> {
                    @Suppress("UNCHECKED_CAST")
                    val items = call.argument<List<Map<String, Any?>>>("notifications")
                    if (items != null) {
                        scope.launch(Dispatchers.IO) {
                            try {
                                val db = AppDatabase.getDatabase(applicationContext)
                                // id is intentionally NOT read back here - letting Room
                                // auto-generate fresh primary keys avoids collisions with
                                // whatever is already in the local database.
                                val entities = items.map { m ->
                                    NotificationEntity(
                                        packageName = m["packageName"] as? String ?: "",
                                        title = m["title"] as? String,
                                        content = m["content"] as? String,
                                        subText = m["subText"] as? String,
                                        timestamp = (m["timestamp"] as? Number)?.toLong() ?: 0L,
                                        category = m["category"] as? String,
                                        groupKey = m["groupKey"] as? String,
                                        isGroupSummary = m["isGroupSummary"] as? Boolean ?: false,
                                        messagingUser = m["messagingUser"] as? String,
                                        isRead = m["isRead"] as? Boolean ?: false,
                                        isStarred = m["isStarred"] as? Boolean ?: false,
                                        tags = m["tags"] as? String,
                                        isOtp = m["isOtp"] as? Boolean ?: false,
                                        extractedCode = m["extractedCode"] as? String,
                                        isPriorityFlagged = m["isPriorityFlagged"] as? Boolean ?: false,
                                        // imagePath deliberately not restored - the actual
                                        // image files aren't part of the backup (see changelog)
                                        recalledAt = (m["recalledAt"] as? Number)?.toLong(),
                                        codeShredded = m["codeShredded"] as? Boolean ?: false,
                                        isOwn = m["isOwn"] as? Boolean ?: false,
                                        earlierText = m["earlierText"] as? String,
                                        sourceDevice = m["sourceDevice"] as? String
                                    )
                                }
                                // Rows already in the archive (the same backup restored
                                // twice, or onto the phone it came from) are skipped.
                                val fresh = if (entities.isEmpty()) entities else {
                                    val first = entities.minOf { it.timestamp }
                                    val last = entities.maxOf { it.timestamp }
                                    val edited = db.notificationDao()
                                        .getEditedBetween(first, last + RestoreDedup.MOVED_MS)
                                    val existing = db.notificationDao().getKeysBetween(first, last) +
                                        RestoreDedup.beforeEdits(edited, entities.map(NotificationKey::of))
                                    RestoreDedup.newOnly(entities, existing, NotificationKey::of)
                                }
                                db.notificationDao().insertAll(fresh)
                                NotificationWidgetProvider.requestUpdate(applicationContext)
                                withContext(Dispatchers.Main) {
                                    result.success(mapOf("restored" to fresh.size, "skipped" to entities.size - fresh.size))
                                }
                            } catch (e: Exception) {
                                withContext(Dispatchers.Main) {
                                    result.error("RESTORE_ERROR", e.message, null)
                                }
                            }
                        }
                    } else {
                        result.error("INVALID_ARGUMENT", "notifications is null", null)
                    }
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    private fun csvEscape(value: Any?): String {
        if (value == null) return ""
        var s = value.toString()
        // A cell starting with = + - @ (or a tab or carriage return) is read as a
        // formula by Excel and Sheets, and notification text comes from other
        // apps: a leading apostrophe keeps it plain text.
        if (s.isNotEmpty() && s[0] in "=+-@\t\r") s = "'$s"
        return "\"${s.replace("\"", "\"\"")}\""
    }
    
    // Extension function for cleaner mapping
    private fun NotificationEntity.toMap(): Map<String, Any?> {
        return mapOf(
            "id" to id,
            "packageName" to packageName,
            "title" to title,
            "content" to content,
            "subText" to subText,
            "timestamp" to timestamp,
            "category" to category,
            "groupKey" to groupKey,
            "isGroupSummary" to isGroupSummary,
            "messagingUser" to messagingUser,
            "isRead" to isRead,
            "isStarred" to isStarred,
            "tags" to tags,
            "isOtp" to isOtp,
            "extractedCode" to extractedCode,
            "isPriorityFlagged" to isPriorityFlagged,
            "imagePath" to imagePath,
            "recalledAt" to recalledAt,
            "codeShredded" to codeShredded,
            "isOwn" to isOwn,
            "earlierText" to earlierText,
            "attachmentPath" to attachmentPath,
            "attachmentType" to attachmentType,
            "attachmentName" to attachmentName,
            "remindAt" to remindAt,
            "digestAt" to digestAt,
            "sourceDevice" to sourceDevice
        )
    }
}
