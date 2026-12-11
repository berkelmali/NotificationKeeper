package com.example.notification_keeper.service

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Person
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import androidx.core.app.NotificationCompat
import com.example.notification_keeper.app.MainActivity
import com.example.notification_keeper.app.R
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import android.util.Log
import java.util.Calendar

class NotificationListener : NotificationListenerService() {
    private val serviceScope = CoroutineScope(Dispatchers.IO)
    private lateinit var database: AppDatabase
    private val imageStore by lazy { NotificationImageStore(applicationContext) }

    // One capture at a time: a chat re-posted twice in quick succession, or
    // re-posted while the shade is being caught up on, must be stored once.
    private val captureLock = Mutex()

    // What was already taken from each notification (see CaptureMemory).
    // Only touched while holding captureLock.
    private val memory by lazy { CaptureMemory.decode(prefs().getString(PREF_CAPTURE_MEMORY, null)) }

    override fun onCreate() {
        super.onCreate()
        database = AppDatabase.getDatabase(applicationContext)
        createAlertChannelIfNeeded()
    }

    // Notification access being on is not the same as Android delivering:
    // some phones (Xiaomi above all) keep access on but drop this binding
    // when they stop the app in the background, and then nothing is kept and
    // nothing says so. These two callbacks are the only reliable signal.
    override fun onListenerConnected() {
        super.onListenerConnected()
        connected = true
        instance = this
        NotificationEvents.emit(NotificationEvents.LISTENER)
        // What arrived while Android was not delivering is still in the shade,
        // unless it was read or withdrawn meanwhile: take it now.
        catchUpOnShade()
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
        connected = false
        if (instance === this) instance = null
        NotificationEvents.emit(NotificationEvents.LISTENER)
        // Android's own advice for a dropped listener. It only undoes a
        // listener's own requestUnbind(), though: one that Android dropped is
        // brought back by the app the next time it opens (see rebind).
        try {
            NotificationListenerService.requestRebind(ComponentName(this, NotificationListener::class.java))
        } catch (e: Exception) {
            Log.w(TAG, "Rebind refused: ${e.message}")
        }
    }

    override fun onDestroy() {
        connected = false
        if (instance === this) instance = null
        super.onDestroy()
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        if (!isWorthKeeping(sbn)) return
        serviceScope.launch {
            try {
                capture(sbn, live = true)
            } catch (e: Exception) {
                Log.e(TAG, "Error processing notification", e)
            }
        }
    }

    /** The cheap checks, made before any work is scheduled. */
    private fun isWorthKeeping(sbn: StatusBarNotification): Boolean {
        val flags = sbn.notification.flags

        // New feature safeguard: never process our own app's notifications
        // (including the instant alerts below) - avoids a feedback loop.
        if (sbn.packageName == applicationContext.packageName) return false

        // Merged from base.apk: ignore ongoing/foreground-service notifications
        // (media playback controls, download progress, etc.) - these are noise, not "kept" content.
        if ((flags and Notification.FLAG_ONGOING_EVENT) != 0) return false

        // BUG FIX: the README promises that noisy group-summary updates are
        // filtered out, but nothing was actually filtering them - the flag was
        // only recorded on the row. A summary ("3 new messages") duplicates the
        // individual notifications that arrive alongside it, so it is dropped
        // here. isGroupSummary stays on the entity for rows captured before
        // this fix.
        return (flags and Notification.FLAG_GROUP_SUMMARY) == 0
    }

    /**
     * Stores what [sbn] holds that the archive does not have yet, and returns
     * how many rows that added. [live] is false when catching up on the shade:
     * then nothing alerts (the news is old) and nothing the user deleted from
     * the archive comes back.
     *
     * A chat notification (MessagingStyle: WhatsApp, Telegram, SMS ...) carries
     * the chat's recent messages, not only the newest. Every one of them not
     * taken from this notification before is stored, so nothing still showing
     * is lost to a burst - Android passes on only some of the re-posts when an
     * app updates a notification several times a second - or to a stretch when
     * Android was not delivering at all.
     */
    private suspend fun capture(sbn: StatusBarNotification, live: Boolean): Int {
        val packageName = sbn.packageName
        val notification = sbn.notification

        // Feature 5 (Clone from Notisave): Quiet Hours.
        // BUG FIX: this used to `return` before storing anything, so an
        // archiver silently lost every notification of the night - the
        // opposite of what Quiet Hours means everywhere else in the app
        // ("tracked quietly, without an alert popup", per the README).
        // The capture now always happens; only the instant alert is
        // suppressed. See the counter below for the "captured quietly"
        // stat surfaced on the dashboard.
        val quietNow = isQuietHoursActive()

        // 1. Check if app is monitored
        val isMonitored = database.appPreferenceDao().isMonitored(packageName) ?: false
        if (!isMonitored) return 0

        // New feature: per-app temporary snooze (separate from Quiet Hours, which is global)
        val snoozedUntil = database.appPreferenceDao().getSnoozedUntil(packageName)
        if (snoozedUntil != null && snoozedUntil > System.currentTimeMillis()) {
            Log.d(TAG, "$packageName is snoozed until $snoozedUntil, skipping")
            return 0
        }

        // 2. Extract Data
        val extras = notification.extras
        val (title, text) = extractTitleAndText(notification)
        val subText = extras.getCharSequence(Notification.EXTRA_SUB_TEXT)?.toString()
        val messages = chatMessages(notification, text, sbn.postTime)

        val keywords = priorityKeywords()
        val saved = mutableListOf<Saved>()
        captureLock.withLock {
            val items = if (messages.isNotEmpty()) {
                val fresh = memory.unseen(sbn.key, messages.map { it.id }).toSet()
                messages.filter { it.id in fresh && worthStoring(it, title) }
            } else {
                // Validate essential data
                if (title.isNullOrBlank() && text.isNullOrBlank()) return 0
                val whole = Item(
                    id = CaptureMemory.plainId(sbn.postTime, title, text),
                    text = text,
                    time = sbn.postTime,
                    ownTime = false,
                    sender = null,
                    bundle = null,
                    newest = true,
                )
                // Catching up must not bring back what the user deleted since.
                if (!live && memory.has(sbn.key, whole.id)) return 0
                listOf(whole)
            }

            for (item in items) {
                // 3. Deduplicate
                if (isAlreadyKept(packageName, title, item)) continue

                // 4. One-time code + Keyword Radar
                val combinedContent = "${title.orEmpty()} ${item.text.orEmpty()}"
                val extractedCode = CodeExtractor.extract(title, item.text)
                val isPriorityFlagged = KeywordMatcher.matches(combinedContent, keywords)

                // 5. Create Entity
                val entity = NotificationEntity(
                    packageName = packageName,
                    title = title,
                    content = item.text,
                    subText = subText,
                    timestamp = item.time,
                    category = notification.category,
                    groupKey = sbn.groupKey,
                    isGroupSummary = false,
                    // BUG FIX: EXTRA_SELF_DISPLAY_NAME is the *device owner's* name
                    // (who the messaging app thinks "you" are), so every chat row was
                    // labelled with the reader instead of the sender. The real sender
                    // lives on the MessagingStyle message; fall back to the old
                    // value only when there is no sender to read.
                    messagingUser = item.sender ?: extras.getString(Notification.EXTRA_SELF_DISPLAY_NAME),
                    isOtp = extractedCode != null,
                    extractedCode = extractedCode,
                    isPriorityFlagged = isPriorityFlagged
                )

                // 6. Store. The text goes in first, on its own: a picture must never
                // be able to cost us the message. Reading a photo means a binder call
                // into the sender app's provider, and that can be slow or stall.
                saved += Saved(database.notificationDao().insert(entity), entity, item)
            }

            val taken = if (messages.isNotEmpty()) messages.map { it.id } else items.map { it.id }
            if (memory.remember(sbn.key, taken)) saveMemory()
        }
        if (saved.isEmpty()) return 0

        NotificationEvents.emit(NotificationEvents.POSTED)
        Log.d(TAG, "Saved ${saved.size} from $packageName (${if (live) "live" else "catch-up"})")

        // Photo vault: keep a private copy of any picture the notification
        // carries, including WhatsApp/Telegram photo messages, so it survives
        // the sender deleting it. Runs right after the insert - not later -
        // because Android revokes our read access to a message photo the
        // moment the notification is withdrawn. After the duplicate check, so
        // re-posts no longer leave an orphaned file behind each time. An earlier
        // message of a chat gets only its own photo, never the newest one's.
        if (photoCaptureEnabled()) {
            for (row in saved) {
                val path = if (row.item.newest) imageStore.capture(notification, row.item.bundle)
                else imageStore.captureMessagePhoto(row.item.bundle)
                path?.let {
                    database.notificationDao().updateImagePath(row.id, it)
                    NotificationEvents.emit(NotificationEvents.UPDATED)
                }
            }
        }

        // Counted here rather than at the top so the dashboard's "captured
        // quietly" number reflects what was actually archived while an alert
        // was held back, not every notification the phone received.
        if (quietNow && live) repeat(saved.size) { incrementQuietHoursCapturedToday() }

        // New feature: refresh the home screen widget with the latest capture
        com.example.notification_keeper.widget.NotificationWidgetProvider.requestUpdate(applicationContext)

        // New feature: instant alert for captured codes / priority matches.
        // Suppressed during Quiet Hours - the capture above still happened -
        // and when catching up, when the news is old.
        if (live && !quietNow) {
            saved.lastOrNull { it.entity.isOtp || it.entity.isPriorityFlagged }?.entity?.let { row ->
                postInstantAlert(row.isOtp, row.isPriorityFlagged, title, row.extractedCode, packageName)
            }
        }
        return saved.size
    }

    /**
     * Whether the archive already has [item]: the same moment and text (or a
     * code shredded since) - for a chat message its own time, whatever the
     * chat's title says by now - or, as before, the same title and text posted
     * within the last two seconds.
     */
    private suspend fun isAlreadyKept(packageName: String, title: String?, item: Item): Boolean {
        val dao = database.notificationDao()
        if (dao.findSameMoment(packageName, item.time, item.text) != null) return true
        if (item.ownTime) return false
        return dao.findDuplicate(packageName, title, item.text, item.time - 2000) != null
    }

    /**
     * Takes what is showing in the shade and not in the archive yet: whatever
     * arrived while Android was not delivering to the listener - the app
     * stopped or frozen in the background, its binding dropped - and is still
     * there.
     */
    private fun catchUpOnShade() {
        val shade = try {
            activeNotifications
        } catch (e: Exception) {
            Log.w(TAG, "Could not read the shade: ${e.message}")
            null
        } ?: return
        serviceScope.launch {
            var saved = 0
            for (sbn in shade) {
                if (!isWorthKeeping(sbn)) continue
                saved += try {
                    capture(sbn, live = false)
                } catch (e: Exception) {
                    Log.e(TAG, "Error catching up on ${sbn.packageName}", e)
                    0
                }
            }
            Log.d(TAG, "Caught up on the shade: ${shade.size} showing, $saved new")
        }
    }

    private fun prefs() = applicationContext.getSharedPreferences(PREFS, MODE_PRIVATE)

    private fun saveMemory() {
        prefs().edit().putString(PREF_CAPTURE_MEMORY, memory.encode()).apply()
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification) {
        // We do not delete from archive when notification is removed.
        // (Pre-API-26 devices land here; they get no removal reason, so the
        // Recall Radar below simply never fires for them.)
    }

    /**
     * New feature A: "Recall Radar".
     *
     * The reason a notification disappears is the one signal Android gives us
     * about *why*. When the user swipes it away we get REASON_CANCEL / _CLICK;
     * when the posting app pulls it back itself we get REASON_APP_CANCEL - which
     * is exactly what a messaging app does the instant a sender deletes ("unsends")
     * a message that was already delivered. That message text is already safe in
     * our archive; all that's missing is the fact that someone tried to take it back.
     *
     * Apps also cancel their own notifications for innocent reasons (you read the
     * chat on your laptop, the app cleans up), so this is a heuristic, not proof.
     * Two guards keep the false-positive rate sane, and the UI is worded as
     * "may have been deleted" rather than stating it as fact:
     *   1. the notification must have been withdrawn within [RECALL_WINDOW_MS] of
     *      being posted - a recall is near-instant, reading a chat usually isn't;
     *   2. it must look like a conversation (message category or a known sender),
     *      because that's the only place "unsend" exists.
     */
    override fun onNotificationRemoved(
        sbn: StatusBarNotification,
        rankingMap: NotificationListenerService.RankingMap?,
        reason: Int
    ) {
        super.onNotificationRemoved(sbn, rankingMap, reason)

        if (sbn.packageName == applicationContext.packageName) return
        if (reason != RECALL_REASON_APP_CANCEL && reason != RECALL_REASON_APP_CANCEL_ALL) return

        val withdrawnAt = System.currentTimeMillis()
        if (withdrawnAt - sbn.postTime > RECALL_WINDOW_MS) return

        val notification = sbn.notification
        if ((notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0) return

        serviceScope.launch {
            try {
                val (title, text) = extractTitleAndText(notification)
                if (title.isNullOrBlank() && text.isNullOrBlank()) return@launch

                val stored = database.notificationDao()
                    .findLatestMatch(sbn.packageName, title, text) ?: return@launch
                if (stored.recalledAt != null) return@launch

                // Only conversations can be "unsent" - skip transactional noise.
                val looksLikeConversation =
                    stored.category == Notification.CATEGORY_MESSAGE || stored.messagingUser != null
                if (!looksLikeConversation) return@launch

                database.notificationDao().markRecalled(stored.id, withdrawnAt)
                NotificationEvents.emit(NotificationEvents.RECALLED)
                Log.d("NotificationListener", "Recall detected for ${sbn.packageName} (id=${stored.id})")

                com.example.notification_keeper.widget.NotificationWidgetProvider
                    .requestUpdate(applicationContext)

                if (!isQuietHoursActive()) {
                    postRecallAlert(stored.messagingUser ?: title, sbn.packageName)
                }
            } catch (e: Exception) {
                Log.e("NotificationListener", "Error processing removal", e)
            }
        }
    }

    /**
     * Shared title/body extraction, used both when a notification arrives and
     * when it is withdrawn - the two must agree exactly, or the Recall Radar
     * would fail to find the row it stored moments earlier.
     *
     * Merged from base.apk: MessagingStyle notifications (WhatsApp, Telegram,
     * Signal, ...) are handled by grabbing the actual last message rather than a
     * possibly stale summary line.
     */
    private fun extractTitleAndText(notification: Notification): Pair<String?, String?> {
        val extras = notification.extras
        val title = extras.getString(Notification.EXTRA_TITLE)
        var text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()

        lastMessageBundle(notification)?.getCharSequence("text")?.toString()?.let { msgText ->
            if (msgText.isNotBlank()) text = msgText
        }

        if (text.isNullOrBlank()) {
            text = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()
        }
        if (text.isNullOrBlank()) {
            text = extras.getString(Notification.EXTRA_SUMMARY_TEXT)
        }
        return title to text
    }

    /** The last entry of a MessagingStyle notification's message array, if any. */
    private fun lastMessageBundle(notification: Notification): Bundle? {
        val extras = notification.extras
        if (!extras.containsKey(Notification.EXTRA_MESSAGES)) return null
        val messages = extras.getParcelableArray(Notification.EXTRA_MESSAGES)
        if (messages.isNullOrEmpty()) return null
        return messages.last() as? Bundle
    }

    /**
     * Every message of a chat notification (MessagingStyle), oldest first;
     * empty for any other notification. The newest keeps the text the listener
     * has always used for it ([newestText], with its fallbacks).
     */
    private fun chatMessages(notification: Notification, newestText: String?, postTime: Long): List<Item> {
        val extras = notification.extras
        if (!extras.containsKey(Notification.EXTRA_MESSAGES)) return emptyList()
        val bundles = extras.getParcelableArray(Notification.EXTRA_MESSAGES)
            ?.mapNotNull { it as? Bundle }
            .orEmpty()
        return bundles.mapIndexed { index, bundle ->
            val newest = index == bundles.lastIndex
            val ownText = bundle.getCharSequence(MESSAGE_KEY_TEXT)?.toString()
            val time = bundle.getLong(MESSAGE_KEY_TIME)
            Item(
                id = CaptureMemory.messageId(time, ownText),
                text = if (newest) newestText else ownText,
                time = if (time > 0) time else postTime,
                ownTime = time > 0,
                sender = senderOf(bundle),
                bundle = bundle,
                newest = newest,
            )
        }
    }

    /**
     * The newest message is kept as it always was; an earlier one only when it
     * has text and someone else wrote it (the device owner's own replies were
     * never the point of an archive).
     */
    private fun worthStoring(message: Item, title: String?): Boolean =
        if (message.newest) !(title.isNullOrBlank() && message.text.isNullOrBlank())
        else !message.text.isNullOrBlank() && message.sender != null

    /**
     * The name of whoever wrote [message]. Newer apps put a [Person] under
     * "sender_person"; older ones put a plain CharSequence under "sender". A
     * null sender means the message came from the device owner.
     */
    private fun senderOf(message: Bundle): String? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val person = message.getParcelable<Person>("sender_person")
            val name = person?.name?.toString()
            if (!name.isNullOrBlank()) return name
        }
        return message.getCharSequence("sender")?.toString()?.takeIf { it.isNotBlank() }
    }

    /** What one archive row is made of: a chat message, or a whole notification. */
    private class Item(
        val id: String,
        val text: String?,
        val time: Long,
        /** [time] is the message's own, not when the notification was posted. */
        val ownTime: Boolean,
        val sender: String?,
        val bundle: Bundle?,
        val newest: Boolean,
    )

    private class Saved(val id: Long, val entity: NotificationEntity, val item: Item)

    /**
     * Feature 5: Check if quiet hours are currently active
     */
    private fun isQuietHoursActive(): Boolean {
        val prefs = applicationContext.getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
        val enabled = prefs.getBoolean("quiet_hours_enabled", false)
        if (!enabled) return false

        val startHour = prefs.getInt("quiet_hours_start_hour", 22)
        val startMinute = prefs.getInt("quiet_hours_start_minute", 0)
        val endHour = prefs.getInt("quiet_hours_end_hour", 7)
        val endMinute = prefs.getInt("quiet_hours_end_minute", 0)

        val now = Calendar.getInstance()
        val currentMinutes = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
        val startMinutes = startHour * 60 + startMinute
        val endMinutes = endHour * 60 + endMinute

        return if (startMinutes <= endMinutes) {
            currentMinutes in startMinutes..endMinutes
        } else {
            currentMinutes >= startMinutes || currentMinutes <= endMinutes
        }
    }

    /**
     * Merged from base.apk: "Keyword Radar". Reads the user's keyword list fresh from
     * SharedPreferences on every notification (rather than caching it in memory), so
     * changes made in Settings take effect immediately without needing to restart the
     * listener service or bind to it from Flutter.
     */
    private fun priorityKeywords(): Set<String> =
        applicationContext.getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
            .getStringSet("priority_keywords", null).orEmpty()

    /**
     * Merged from base.apk: feeds the "quiet hours" stat exposed via
     * MainActivity.getStats(). Stored per-calendar-day so it naturally resets at midnight
     * without needing a separate scheduled job (MainActivity does the matching
     * day check when it reads the value back).
     *
     * Since the Quiet Hours fix this counts notifications captured *quietly*
     * (stored, but with the instant alert withheld) rather than notifications
     * thrown away.
     */
    private fun incrementQuietHoursCapturedToday() {
        val prefs = applicationContext.getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
        val today = Calendar.getInstance().get(Calendar.DAY_OF_YEAR)
        val storedDay = prefs.getInt("quiet_hours_skipped_day", -1)
        val currentCount = if (storedDay == today) prefs.getInt("quiet_hours_skipped_today", 0) else 0

        prefs.edit()
            .putInt("quiet_hours_skipped_day", today)
            .putInt("quiet_hours_skipped_today", currentCount + 1)
            .apply()
    }

    /** Whether the vault is on (set by MainActivity; the widget reads it too). */
    private fun vaultOn(): Boolean =
        applicationContext.getSharedPreferences(PREFS, MODE_PRIVATE)
            .getBoolean(com.example.notification_keeper.widget.NotificationWidgetProvider.PREF_VAULT_ON, false)

    /** Photo vault switch, Settings > Photos. On by default. */
    private fun photoCaptureEnabled(): Boolean =
        applicationContext.getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
            .getBoolean(PREF_CAPTURE_PHOTOS, true)

    private fun createAlertChannelIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java)
            val channel = NotificationChannel(
                ALERT_CHANNEL_ID,
                getString(R.string.alert_channel_name),
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = getString(R.string.alert_channel_description)
            }
            manager?.createNotificationChannel(channel)
        }
    }

    /**
     * New feature: post a local notification immediately when a verification code or
     * a Keyword Radar match is captured, so the user doesn't have to open the app to
     * notice. Opt-out via Settings > Instant Alerts (defaults to on).
     */
    private fun postInstantAlert(
        isOtp: Boolean,
        isPriority: Boolean,
        title: String?,
        extractedCode: String?,
        sourcePackage: String
    ) {
        val prefs = applicationContext.getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
        val alertsEnabled = prefs.getBoolean("instant_alerts_enabled", true)
        if (!alertsEnabled) return

        val alertTitle = getString(
            if (isOtp) R.string.alert_code_title else R.string.alert_priority_title
        )
        // What it may say (see InstantAlertPlan): with the vault on, neither
        // the code nor the title, and no "Copy code" button.
        val plan = InstantAlertPlan.capture(isOtp, title, extractedCode, vaultOn())
        val alertText = when (val body = plan.body) {
            is InstantAlertPlan.Body.Code -> getString(R.string.alert_code_body, body.code)
            is InstantAlertPlan.Body.Text -> body.text
            InstantAlertPlan.Body.Locked -> getString(R.string.alert_locked_body)
            InstantAlertPlan.Body.Fallback -> getString(R.string.alert_fallback_body)
        }
        // Unique-ish ID per app so alerts from different apps don't overwrite each other
        val notificationId = sourcePackage.hashCode()

        val launchIntent = Intent(applicationContext, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            applicationContext,
            0,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = NotificationCompat.Builder(applicationContext, ALERT_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(alertTitle)
            .setContentText(alertText)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)

        // "Copy code": the code goes to the clipboard without opening the app.
        // The intent is explicit and immutable, and only reaches our own
        // unexported receiver.
        plan.copyCode?.let { code ->
            val copyIntent = Intent(applicationContext, CopyCodeReceiver::class.java).apply {
                putExtra(CopyCodeReceiver.EXTRA_CODE, code)
                putExtra(CopyCodeReceiver.EXTRA_NOTIFICATION_ID, notificationId)
            }
            val copyPending = PendingIntent.getBroadcast(
                applicationContext,
                notificationId,
                copyIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            builder.addAction(0, getString(R.string.alert_copy_code), copyPending)
        }
        val notification = builder.build()

        try {
            val manager = getSystemService(NotificationManager::class.java)
            manager?.notify(notificationId, notification)
        } catch (e: SecurityException) {
            // POST_NOTIFICATIONS not granted - silently skip, the notification is
            // already safely stored in the archive regardless.
            Log.w("NotificationListener", "Could not post instant alert: ${e.message}")
        }
    }

    /**
     * New feature A: tells the user that something was taken back. The content
     * itself is deliberately not repeated here - the point is to send them to
     * the archive, where the message survives.
     */
    private fun postRecallAlert(who: String?, sourcePackage: String) {
        val prefs = applicationContext.getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
        if (!prefs.getBoolean("instant_alerts_enabled", true)) return

        val launchIntent = Intent(applicationContext, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            applicationContext,
            1,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(applicationContext, ALERT_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(getString(R.string.recall_alert_title))
            .setContentText(
                // Who deleted it - unless the vault is on (see InstantAlertPlan).
                when (val body = InstantAlertPlan.recall(who, vaultOn())) {
                    is InstantAlertPlan.Body.Text -> getString(R.string.recall_alert_body, body.text)
                    else -> getString(R.string.recall_alert_body_generic)
                }
            )
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        try {
            val manager = getSystemService(NotificationManager::class.java)
            manager?.notify("recall_$sourcePackage".hashCode(), notification)
        } catch (e: SecurityException) {
            Log.w("NotificationListener", "Could not post recall alert: ${e.message}")
        }
    }

    companion object {
        private const val ALERT_CHANNEL_ID = "instant_alerts"

        /** True while Android is delivering notifications to this listener. */
        @Volatile
        var connected = false
            private set

        /** The listener Android is delivering to right now, if any. */
        @Volatile
        private var instance: NotificationListener? = null

        /**
         * Takes what is in the shade and not archived yet, if Android is
         * delivering right now: for when the app comes back to the front, after a
         * stretch in the background where it may have been frozen or stopped.
         */
        fun catchUp() {
            instance?.catchUpOnShade()
        }

        /**
         * Makes Android bind the listener again. requestRebind() on its own only
         * undoes a listener's own requestUnbind(): a listener Android dropped -
         * a Xiaomi phone stopping the app in the background, a binding that died
         * twice - stays dropped, however long notification access is on, until
         * the listener's component changes. Switching it off and on is that
         * change. Called only while the listener is not bound, so there is
         * nothing to interrupt.
         *
         * Both steps must come back to back, with DONT_KILL_APP: Android then
         * reports them a second later as one change, by which time the listener
         * is on again. Seen switched off, it would be taken out of notification
         * access altogether ([ensureEnabled] is the safety net).
         */
        fun rebind(context: Context): Boolean {
            val component = ComponentName(context, NotificationListener::class.java)
            try {
                NotificationListenerService.requestRebind(component)
            } catch (e: Exception) {
                Log.w(TAG, "Rebind refused: ${e.message}")
            }
            return try {
                val pm = context.packageManager
                pm.setComponentEnabledSetting(
                    component, PackageManager.COMPONENT_ENABLED_STATE_DISABLED, PackageManager.DONT_KILL_APP
                )
                pm.setComponentEnabledSetting(
                    component, PackageManager.COMPONENT_ENABLED_STATE_DEFAULT, PackageManager.DONT_KILL_APP
                )
                Log.d(TAG, "Switched the listener off and on to have it bound again")
                true
            } catch (e: Exception) {
                Log.w(TAG, "Could not switch the listener off and on: ${e.message}")
                false
            }
        }

        /**
         * Switches the listener back on if a [rebind] was cut short between its
         * two steps. Android sees both steps as one change only because they
         * come together; a listener left switched off can never be bound, and
         * Android would also drop it from notification access. Costs nothing
         * when it is on, which is always, so it runs at every app start.
         */
        fun ensureEnabled(context: Context) {
            val component = ComponentName(context, NotificationListener::class.java)
            try {
                val pm = context.packageManager
                if (pm.getComponentEnabledSetting(component) == PackageManager.COMPONENT_ENABLED_STATE_DISABLED) {
                    pm.setComponentEnabledSetting(
                        component, PackageManager.COMPONENT_ENABLED_STATE_DEFAULT, PackageManager.DONT_KILL_APP
                    )
                    Log.w(TAG, "The listener was left switched off; switched it back on")
                }
            } catch (e: Exception) {
                Log.w(TAG, "Could not check the listener: ${e.message}")
            }
        }

        private const val TAG = "NotificationListener"
        private const val PREFS = "notification_keeper_prefs"

        /** What was already taken from each notification (CaptureMemory.encode). */
        private const val PREF_CAPTURE_MEMORY = "capture_memory"

        /** SharedPreferences key for the photo vault switch (read by MainActivity too). */
        const val PREF_CAPTURE_PHOTOS = "capture_photos_enabled"

        // Notification.MessagingStyle.Message bundle keys for the text and timestamp.
        private const val MESSAGE_KEY_TEXT = "text"
        private const val MESSAGE_KEY_TIME = "time"

        // NotificationListenerService.REASON_APP_CANCEL / _ALL. Spelled out as
        // literals so the Recall Radar compiles and links on the API 21+ range
        // this app supports - the constants themselves only exist from API 26,
        // which is also the first version that reports a removal reason at all.
        private const val RECALL_REASON_APP_CANCEL = 8
        private const val RECALL_REASON_APP_CANCEL_ALL = 9

        // How soon after posting a withdrawal still counts as a "recall".
        // Deleting a message you just sent happens in seconds; an app clearing a
        // notification because you read the chat elsewhere usually takes longer.
        private const val RECALL_WINDOW_MS = 60_000L
    }
}
