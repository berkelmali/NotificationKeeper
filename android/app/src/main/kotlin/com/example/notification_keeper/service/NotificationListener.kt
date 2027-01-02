package com.example.notification_keeper.service

import android.annotation.SuppressLint
import android.app.LocaleManager
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Person
import android.app.RemoteInput
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.content.res.Resources
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.provider.Telephony
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import androidx.core.app.NotificationCompat
import com.example.notification_keeper.app.R
import com.example.notification_keeper.apps.AppCatalog
import com.example.notification_keeper.bridge.Bridge
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.media.DownloadedMedia
import com.example.notification_keeper.media.FileStore
import com.example.notification_keeper.media.FileType
import com.example.notification_keeper.media.KeptFiles
import com.example.notification_keeper.rules.Planner
import com.example.notification_keeper.rules.Rule
import com.example.notification_keeper.rules.Verdict
import com.example.notification_keeper.service.ShownAlerts.about
import com.example.notification_keeper.widget.NotificationWidgetProvider
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import android.util.Log
import java.util.Calendar
import java.util.concurrent.ConcurrentHashMap

class NotificationListener : NotificationListenerService() {
    // Supervised, so one capture that fails cannot stop every later one.
    private val serviceScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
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
        alive = this
        database = AppDatabase.getDatabase(applicationContext)
        for (channel in listOf(AlertChannel.CODES, AlertChannel.ALERTS)) channel.prepare(this)
    }

    // Notification access being on is not the same as Android delivering:
    // some phones (Xiaomi above all) keep access on but drop this binding
    // when they stop the app in the background, and then nothing is kept and
    // nothing says so. These two callbacks are the only reliable signal.
    override fun onListenerConnected() {
        super.onListenerConnected()
        connected = true
        instance = this
        ListenerHealth.note(this, delivers = true)
        NotificationEvents.emit(NotificationEvents.LISTENER)
        // What arrived while Android was not delivering is still in the shade,
        // unless it was read or withdrawn meanwhile: take it now.
        catchUpOnShade()
        // The phone was restarted, or the app stopped: the bridge is looked after again.
        Bridge.of(applicationContext)?.let { bridge -> bridge.launch { bridge.sync() } }
        // A restart of the phone drops the alarm for digests and reminders.
        serviceScope.launch { Planner.run(applicationContext) }
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
        connected = false
        ListenerHealth.note(this, delivers = false)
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

    // What it is still working on is not cancelled: each is short, and one cut
    // off between a row and its photo, or before it is remembered, would lose the
    // photo or come twice.
    override fun onDestroy() {
        if (connected) ListenerHealth.note(this, delivers = false)
        connected = false
        if (instance === this) instance = null
        if (alive === this) alive = null
        super.onDestroy()
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        ListenerHealth.note(this, delivers = true)
        if (sbn.packageName == packageName) return SelfTest.passed(sbn)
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
        val why = whyNot(sbn) ?: return sbn.packageName != applicationContext.packageName
        CaptureLog.add(sbn.packageName, why)
        return false
    }

    private fun whyNot(sbn: StatusBarNotification): CaptureLog.Outcome? {
        val flags = sbn.notification.flags

        // New feature safeguard: never process our own app's notifications
        // (including the instant alerts below) - avoids a feedback loop.
        if (sbn.packageName == applicationContext.packageName) return null

        // Merged from base.apk: ignore ongoing/foreground-service notifications
        // (media playback controls, download progress, etc.) - these are noise, not "kept" content.
        if ((flags and Notification.FLAG_ONGOING_EVENT) != 0) return CaptureLog.Outcome.ONGOING

        // BUG FIX: the README promises that noisy group-summary updates are
        // filtered out, but nothing was actually filtering them - the flag was
        // only recorded on the row. A summary ("3 new messages") duplicates the
        // individual notifications that arrive alongside it, so it is dropped
        // here. isGroupSummary stays on the entity for rows captured before
        // this fix.
        if ((flags and Notification.FLAG_GROUP_SUMMARY) != 0) return CaptureLog.Outcome.SUMMARY

        // A paused player is no longer "ongoing", so that it can be swiped away:
        // without this, every song paused became a notification in the archive.
        val player = sbn.notification.category == Notification.CATEGORY_TRANSPORT ||
            sbn.notification.extras.containsKey(Notification.EXTRA_MEDIA_SESSION)
        return if (player) CaptureLog.Outcome.PLAYER else null
    }

    /** A download, an upload, an order on its way: posted again as it moves along. */
    private fun showsProgress(notification: Notification): Boolean {
        val extras = notification.extras
        return notification.category == Notification.CATEGORY_PROGRESS ||
            extras.getInt(Notification.EXTRA_PROGRESS_MAX, 0) > 0 ||
            extras.getBoolean(Notification.EXTRA_PROGRESS_INDETERMINATE, false)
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
     *
     * The same comparison tells what a re-post without a new message is about:
     * a photo that has loaded since, or a message its sender edited or deleted.
     */
    internal suspend fun capture(sbn: StatusBarNotification, live: Boolean): Int {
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
        val quietNow = QuietHours.isNow(applicationContext)

        // 1. Check if app is monitored
        val app = database.appPreferenceDao().get(packageName)
        if (app == null || !app.isMonitored) {
            CaptureLog.add(packageName, CaptureLog.Outcome.NOT_MONITORED)
            return 0
        }

        // New feature: per-app temporary snooze (separate from Quiet Hours, which is global)
        // It goes by when this was posted, and what it holds is remembered: it is
        // still in the shade when the pause is over, and then stays out as well.
        // What is kept already is still marked when its sender deletes it.
        val paused = app.isPausedAt(sbn.postTime, System.currentTimeMillis())

        // 2. Extract Data
        val items = itemsOf(sbn)
        if (items.isEmpty()) {
            CaptureLog.add(packageName, CaptureLog.Outcome.EMPTY)
            return 0
        }

        // What the user's rules say about each of its messages.
        val rules = Planner.rules(applicationContext)
        val verdicts = items.associateWith { verdictOn(it, packageName, rules) }
        var discarded = 0
        var leftOut = false

        // Kept apart from what is remembered of the chat itself: a post Android
        // hid says nothing about which of its messages are still there. Its row
        // says who hid the text, or it would look like this app's doing.
        val hidden = isHiddenByAndroid(notification)
        val key = if (hidden) sbn.key + HIDDEN_KEY else sbn.key
        val subText = if (hidden) getString(R.string.hidden_by_android)
        else notification.extras.getCharSequence(Notification.EXTRA_SUB_TEXT)?.toString()
        val keywords = priorityKeywords()
        val titleOnly = app.titleOnly
        val photosOn = photoCaptureEnabled()
        val keepPhotos = photosOn && !titleOnly
        val saved = mutableListOf<Saved>()
        val latePhotos = mutableListOf<Saved>()
        val edited = mutableListOf<Long>()
        val deleted: Deleted
        captureLock.withLock {
            // One whose code is destroyed is remembered without it (see CodeTraces).
            val wiped = items.map(::wiped)
            memory.known(key, items.map { it.id }, wiped).forEachIndexed { i, id -> items[i].id = id }
            val ids = items.map { it.id }
            // 3. Only what the last post of this notification did not have yet.
            // That includes a photo of a message it did have: apps post a photo
            // message at once and add the photo when it has loaded.
            val fresh = memory.unseen(key, ids).toSet()
            // Those that are left out with the text are remembered too, or they
            // would come after all once the app is kept in full again.
            fun photoIds() = if (!photosOn) emptyList()
            else items.filter { it.hasPicture }.map { CaptureMemory.pictureId(it.id) }
            val freshPhotos = memory.unseen(key, photoIds()).toSet()
            // An older post than the last one taken can still hold a message the
            // newer one no longer had. What it lacks says nothing.
            val now = System.currentTimeMillis()
            val outdated = memory.isOutdated(key, sbn.postTime, now)
            deleted = if (outdated) Deleted() else deletedSince(sbn, key, items, wiped)
            val editedFrom = if (outdated) emptyMap() else memory.edited(key, ids)

            for ((i, item) in items.withIndex()) {
                // A post after the pause can bring what was written during it. Not
                // so the newest message, which it is for: that one came just now.
                val cameNow = item.newest && item.id !in editedFrom
                if (paused || !cameNow && app.isPausedAt(item.time, now)) {
                    leftOut = true
                    continue
                }
                if (item.isCaption || item.id in deleted.notices) continue
                val isNew = item.id in fresh
                val photoIsNew = keepPhotos && item.hasPicture &&
                    if (item.bundle == null) isNew else CaptureMemory.pictureId(item.id) in freshPhotos
                if (isNew && !worthStoring(item) || !isNew && !photoIsNew) continue

                // 4. Deduplicate
                val before = editedFrom[item.id]?.let { rowBeforeEdit(sbn, it, item) }
                // What it says now is no more to be kept than what it said.
                if (before != null && titleOnly) continue
                if (before != null) {
                    keepEdit(before, item, keywords)
                    edited += before.id
                }
                val place = if (titleOnly) items.take(i + 1).count { it.time == item.time && it.chat == item.chat && !it.isCaption } else 0
                val kept = before ?: keptRow(packageName, key, item, keepPhotos, place)
                if (kept != null) {
                    if (photoIsNew && kept.imagePath == null) latePhotos += Saved(kept.id, kept, item)
                    // Come back under another notification, say, after its code was destroyed.
                    val said = wiped[i]
                    if (before == null && kept.codeShredded && said != null) {
                        item.id = CaptureMemory.reworded(item.id, said, items.mapTo(mutableSetOf()) { it.id })
                    }
                    continue
                }
                // The user deleted this message; its photo has nowhere to go.
                if (!isNew) continue

                // 5. One-time code + Keyword Radar
                val extractedCode = CodeExtractor.extract(item.title, item.text)
                val isOwn = isOwn(item, notification, packageName)

                val verdict = verdicts.getValue(item)
                if (verdict.discard && extractedCode == null && !isOwn && !saysKeyword(item, keywords)) {
                    discarded++
                    continue
                }

                // 6. Create Entity
                val whole = NotificationEntity(
                    packageName = packageName,
                    title = item.title,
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
                    messagingUser = writerOf(item, notification),
                    // Nobody needs to be told of what they wrote themselves.
                    isRead = isOwn,
                    isOtp = extractedCode != null,
                    extractedCode = extractedCode,
                    isPriorityFlagged = !isOwn && (verdict.alert || saysKeyword(item, keywords)),
                    isOwn = isOwn,
                    isStarred = verdict.star,
                    tags = verdict.tags,
                    digestAt = if (verdict.digest && extractedCode == null) 0 else null
                )
                val entity = if (titleOnly) TitleOnly.of(applicationContext, whole) else whole
                // Nor may the memory have a number the code could be found by.
                if (titleOnly) wiped[i]?.let { said ->
                    item.id = CaptureMemory.reworded(item.id, said, items.mapTo(mutableSetOf()) { it.id })
                }

                // 7. Store. The text goes in first, on its own: a picture must never
                // be able to cost us the message. Reading a photo means a binder call
                // into the sender app's provider, and that can be slow or stall.
                saved += Saved(database.notificationDao().insert(entity), entity, item)
            }

            for (row in deleted.rows + deleted.maybe) {
                database.notificationDao().markRecalled(row.id, maxOf(sbn.postTime, row.timestamp))
            }
            if (!outdated) {
                val lines = if (showsProgress(notification)) PROGRESS_LINES else 0
                // What an edit says during a pause stays out, now and later. The
                // row is still to be found, should the message be deleted.
                val unsaved = if (paused) editedFrom - deleted.notices else emptyMap()
                if (memory.remember(key, items.map { it.id } + photoIds(), sbn.postTime, keep = lines, unsaved)) saveMemory()
            }
        }
        if (deleted.rows.isNotEmpty() || deleted.maybe.isNotEmpty()) {
            announceRecall(
                deleted.maybe + deleted.rows, packageName,
                certain = deleted.rows.isNotEmpty(), alert = live && !quietNow && !paused
            )
        }
        if (edited.isNotEmpty()) {
            Log.d(TAG, "${edited.size} message(s) edited in $packageName")
            NotificationEvents.emit(NotificationEvents.UPDATED, edited)
            NotificationWidgetProvider.requestUpdate(applicationContext)
        }
        CaptureLog.add(
            packageName,
            when {
                saved.isNotEmpty() -> CaptureLog.Outcome.KEPT
                discarded > 0 -> CaptureLog.Outcome.DISCARDED
                paused -> CaptureLog.Outcome.PAUSED
                else -> CaptureLog.Outcome.KNOWN
            }
        )
        // What is not kept, for the pause it came in, is still to be read there.
        var sweep = !leftOut && !hidden && sbn.isClearable && items.all { mayGo(it, verdicts.getValue(it), keywords) }
        if (saved.isEmpty() && latePhotos.isEmpty()) {
            if (sweep) takeAway(sbn)
            return 0
        }

        if (saved.isNotEmpty()) {
            NotificationEvents.emit(NotificationEvents.POSTED, saved.map { it.id })
            // To the paired phone, if there is one. Before the photos: a code is waited for.
            Bridge.of(applicationContext)?.captured(saved.filter { !it.item.isHidden }.map { it.entity.copy(id = it.id) })
        }
        Log.d(
            TAG,
            "Saved ${saved.size} from $packageName (${if (live) "live" else "catch-up"})" +
                if (latePhotos.isEmpty()) "" else ", ${latePhotos.size} photo(s) came late"
        )

        // Photo vault: keep a private copy of any picture the notification
        // carries, including WhatsApp/Telegram photo messages, so it survives
        // the sender deleting it. Runs right after the insert - not later -
        // because Android revokes our read access to a message photo the
        // moment the notification is withdrawn. After the duplicate check, so
        // re-posts no longer leave an orphaned file behind each time. An earlier
        // message of a chat gets only its own photo, never the newest one's.
        if (keepPhotos) {
            for (row in saved + latePhotos) {
                val path = if (row.item.newest) imageStore.capture(notification, row.item.bundle)
                else imageStore.captureMessagePhoto(row.item.bundle)
                if (path == null) {
                    // Nor is a photo gone that the chat still has.
                    if (row.item.hasPicture) sweep = false
                    if (row.item.bundle != null && row.item.hasPicture) {
                        // It could not be read, or not yet: try again with the next post.
                        captureLock.withLock {
                            if (memory.forget(key, CaptureMemory.pictureId(row.item.id))) saveMemory()
                        }
                    }
                    continue
                }
                if (database.notificationDao().attachImage(row.id, path) > 0) {
                    NotificationEvents.emit(NotificationEvents.UPDATED, listOf(row.id))
                } else {
                    // Deleted from the archive while the photo was being read.
                    imageStore.delete(path)
                }
            }
        }
        // A voice message, a video or a document, where the app attaches it. Most do
        // not: then it is taken from the folder the app downloads to, if the user
        // picked that (see DownloadedMedia).
        if (!titleOnly) for (row in saved) keepFile(row)
        // Not before: its photo and file can only be read while it is there.
        if (sweep) takeAway(sbn)
        DownloadedMedia.expect(
            applicationContext, serviceScope, packageName, saved.filter { !it.entity.isOwn }.map { it.entity.copy(id = it.id) }, live
        )
        if (saved.isEmpty()) return 0
        KeptFiles.makeRoom(applicationContext)

        // Counted here rather than at the top so the dashboard's "captured
        // quietly" number reflects what was actually archived while an alert
        // was held back, not every notification the phone received.
        if (quietNow && live) repeat(saved.size) { incrementQuietHoursCapturedToday() }

        // New feature: refresh the home screen widget with the latest capture
        NotificationWidgetProvider.requestUpdate(applicationContext)

        // New feature: instant alert for captured codes / priority matches.
        // Suppressed during Quiet Hours - the capture above still happened -
        // and when catching up, when the news is old.
        if (live) {
            // A rule can ask for an alert in quiet hours as well.
            saved.lastOrNull {
                !it.entity.isOwn && if (quietNow) verdicts.getValue(it.item).alert
                else it.entity.isOtp || it.entity.isPriorityFlagged
            }?.let {
                postInstantAlert(it.entity, it.id)
            }
        }
        return saved.size
    }

    /**
     * The archive row that already holds [item], if any: the same chat, moment
     * and text (see [ArchiveMatch]) or, for a notification that is not a chat,
     * the same title and text posted within the last two seconds. An app that
     * posts first and adds the picture once it has loaded gets longer than that,
     * but only for the same notification [key].
     *
     * Of an app that is kept without its text (see [TitleOnly]), [place] is which
     * of its chat's messages of that moment this is, from 1; otherwise 0. The row
     * has nothing else to know it by, so that only counts where the memory of
     * [key] is gone.
     */
    private suspend fun keptRow(
        packageName: String,
        key: String,
        item: Item,
        keepPhotos: Boolean,
        place: Int,
    ): NotificationEntity? {
        val dao = database.notificationDao()
        val sameMoment = dao.getAtMoment(packageName, item.time)
        // All that is known of a message Android hid is when it was sent: the
        // row of that moment is this message, with its text or without.
        if (item.isHidden && sameMoment.isNotEmpty()) return sameMoment.first()
        ArchiveMatch.find(sameMoment, item.chat, item.text, item.nth)?.let { return it }
        if (place > 0) {
            return if (memory.knows(key)) null else ArchiveMatch.textless(sameMoment, item.chat).getOrNull(place - 1)
        }
        if (item.ownTime || item.nth > 1) return null
        dao.findDuplicate(packageName, item.title, item.text, item.time - DUPLICATE_WINDOW_MS)?.let { return it }
        if (!keepPhotos || !item.hasPicture || !memory.lackedPicture(key, item.id)) return null
        return dao.findWithoutPicture(packageName, item.title, item.text, item.time - LATE_PICTURE_WINDOW_MS)
    }

    private fun verdictOn(item: Item, packageName: String, rules: List<Rule>): Verdict {
        if (rules.isEmpty() || item.isHidden) return Verdict.NONE
        val at = Calendar.getInstance().apply { timeInMillis = item.time }
        return Verdict.of(
            rules, packageName, "${item.title.orEmpty()} ${item.text.orEmpty()}",
            at.get(Calendar.HOUR_OF_DAY) * 60 + at.get(Calendar.MINUTE)
        )
    }

    /** Whether [item] may disappear from the shade: never a code, or what the user looks out for. */
    private fun mayGo(item: Item, verdict: Verdict, keywords: Set<String>): Boolean =
        verdict.sweep && !item.isHidden && CodeExtractor.extract(item.title, item.text) == null && !saysKeyword(item, keywords)

    /**
     * Clears [sbn] from the shade, as one of the user's rules says, once what it
     * brought is kept. Every message in it is one the rule is about: one from
     * somebody else in the same chat keeps all of it there.
     */
    private fun takeAway(sbn: StatusBarNotification) {
        clear(sbn.key)
        CaptureLog.add(sbn.packageName, CaptureLog.Outcome.SWEPT)
        // The summary of a group is left behind when the last of the group goes.
        val group = try {
            activeNotifications.orEmpty().filter {
                it.key != sbn.key && it.packageName == sbn.packageName && it.groupKey == sbn.groupKey
            }
        } catch (e: Exception) {
            emptyList()
        }
        val summary = group.singleOrNull()?.takeIf { it.notification.flags and Notification.FLAG_GROUP_SUMMARY != 0 }
        if (summary != null) clear(summary.key)
    }

    /** Takes a notification out of the shade; a test puts something else here. */
    internal var clear: (String) -> Unit = { cancelNotification(it) }

    /** What is in the shade; likewise. */
    internal var showing: () -> Array<StatusBarNotification>? = { activeNotifications }

    /** Keeps the file a chat message was posted with. */
    private suspend fun keepFile(row: Saved) {
        val (uri, type) = row.item.bundle?.let(imageStore::fileOf) ?: return
        val path = try {
            contentResolver.openInputStream(uri)?.use {
                FileStore(applicationContext).save(it, "file.${FileType.extension(type)}")
            }
        } catch (e: Exception) {
            Log.w(TAG, "No access to a message's file: ${e.message}")
            null
        } ?: return
        if (DownloadedMedia.attach(applicationContext, row.id, path, type, null)) {
            NotificationEvents.emit(NotificationEvents.UPDATED, listOf(row.id))
        }
    }

    /** Whether [item] says one of the user's [keywords]. */
    private fun saysKeyword(item: Item, keywords: Set<String>): Boolean =
        KeywordMatcher.matches("${item.title.orEmpty()} ${item.text.orEmpty()}", keywords)

    /**
     * Whether the phone's owner wrote [item]: an answer typed into the
     * notification comes back in it, as a message without a sender. That only
     * means something where the others have one, and some apps never say who
     * wrote.
     */
    private suspend fun isOwn(item: Item, notification: Notification, packageName: String): Boolean =
        item.bundle != null && !item.hasSender &&
            database.notificationDao().namesSenders(packageName, ownName(notification))

    /** Who wrote [item], as its row says it. */
    private fun writerOf(item: Item, notification: Notification): String? =
        item.sender ?: if (item.hasSender) null else ownName(notification)

    /**
     * The archive row of the message that [item] was as [id], before its sender
     * edited it. Null when the user deleted it from the archive, and when it is
     * not the same person's: then [item] is a message like any other.
     */
    private suspend fun rowBeforeEdit(sbn: StatusBarNotification, id: String, item: Item): NotificationEntity? =
        if (DeletionNotice.matches(item.text)) null
        else rowOf(sbn, id)?.takeIf { it.messagingUser == writerOf(item, sbn.notification) }

    /**
     * The message in [row] now says what [item] says. What it said before stays
     * with it, and so does what is known of a code in that.
     */
    private suspend fun keepEdit(row: NotificationEntity, item: Item, keywords: Set<String>) {
        val code = CodeExtractor.extract(item.title, item.text)
        database.notificationDao().updateEdited(
            id = row.id,
            content = item.text,
            earlierText = if (row.content == item.text) row.earlierText else EditHistory.add(row.earlierText, row.content),
            timestamp = item.time,
            isOtp = row.isOtp || code != null,
            extractedCode = code ?: row.extractedCode,
            codeShredded = row.codeShredded && code == null,
            isPriorityFlagged = row.isPriorityFlagged || !row.isOwn && saysKeyword(item, keywords),
        )
    }

    /** What a post shows was deleted since the one before it. */
    private class Deleted(
        /** The deleted messages, as the archive has them. */
        val rows: List<NotificationEntity> = emptyList(),
        /** A message that a notice seems to stand for. */
        val maybe: List<NotificationEntity> = emptyList(),
        /** The ids of "This message was deleted" lines in the place of [rows]. */
        val notices: Set<String> = emptySet(),
    )

    /**
     * What was deleted from this notification since its last post, going by
     * [items], what it holds now: messages that are gone from the middle of the
     * chat, and messages with a notice in their place (see [CaptureMemory]).
     *
     * A notice in the place of a message is not stored. Any other is kept like
     * the text it may well be: somebody can write "Mesaj silindi".
     */
    private suspend fun deletedSince(
        sbn: StatusBarNotification, key: String, items: List<Item>, wiped: List<CaptureMemory.Said?>,
    ): Deleted {
        val ids = items.map { it.id }
        val notices = items.filter { DeletionNotice.matches(it.text) }.map { it.id }
        val replaced = memory.replacedBy(key, notices, ids)
        var gone = memory.takenBack(key, ids, wiped)
        // An SMS cannot be taken back; the SMS app itself deletes used codes.
        if (gone.isNotEmpty() && isSmsApp(sbn.packageName)) gone = emptyList()
        gone = (gone + replaced.values).distinct()
        val maybe = if (gone.isNotEmpty()) null
        else notices.firstNotNullOfOrNull { memory.probablyReplacedBy(key, it, ids) }
        return Deleted(deletedRows(sbn, gone), deletedRows(sbn, listOfNotNull(maybe)), replaced.keys)
    }

    /** What [item] says without the code in it, if that is what its id is of. */
    private fun wiped(item: Item): CaptureMemory.Said? {
        if (CaptureMemory.Moment.of(item.id.trimStart('c'))?.textHash != item.text.hashCode()) return null
        return CodeTraces.wiped(item.title, item.text, CodeExtractor.extract(item.title, item.text))
    }

    /** The rows of the messages remembered as [ids] that can be, and are not yet, marked as deleted. */
    private suspend fun deletedRows(sbn: StatusBarNotification, ids: List<String>): List<NotificationEntity> =
        ids.mapNotNull { rowOf(sbn, it) }
            .filter { it.recalledAt == null && isSomeonesMessage(it, sbn.notification) }

    /** The archive row of what [CaptureMemory] remembers of [sbn] as [id], unless the user deleted it. */
    private suspend fun rowOf(sbn: StatusBarNotification, id: String): NotificationEntity? {
        val moment = CaptureMemory.Moment.of(memory.keptAs(sbn.key, id)) ?: return null
        val rows = database.notificationDao().getAtMoment(sbn.packageName, moment.time)
        val chat = chatOf(sbn.notification)
        ArchiveMatch.find(rows, chat, moment)?.let { return it }
        // Kept without its text, it has to be the only one.
        val textless = ArchiveMatch.textless(rows, chat).singleOrNull() ?: return null
        return textless.takeIf { database.appPreferenceDao().get(sbn.packageName)?.titleOnly == true }
    }

    private fun isSmsApp(packageName: String): Boolean =
        packageName == Telephony.Sms.getDefaultSmsPackage(applicationContext)

    /** Only a message somebody else wrote can be deleted by its sender. */
    private fun isSomeonesMessage(row: NotificationEntity, notification: Notification): Boolean {
        if (row.isOwn || row.category != Notification.CATEGORY_MESSAGE && row.messagingUser == null) return false
        val self = ownName(notification)
        return self == null || row.messagingUser != self
    }

    /** What the messaging app calls the phone's owner ("You", "Siz", their name). */
    private fun ownName(notification: Notification): String? =
        notification.extras.getCharSequence(Notification.EXTRA_SELF_DISPLAY_NAME)?.toString()
            ?.takeIf { it.isNotBlank() }

    /**
     * [rows] were just marked as deleted by their sender: tells the app, the
     * widget and the user. [certain] is false when the only sign is that the
     * whole notification went away, which reading the chat elsewhere does too.
     */
    private fun announceRecall(
        rows: List<NotificationEntity>,
        packageName: String,
        certain: Boolean,
        alert: Boolean,
    ) {
        Log.d(TAG, "Recall detected for $packageName (${rows.joinToString { "id=${it.id}" }})")
        NotificationEvents.emit(NotificationEvents.RECALLED, rows.map { it.id })
        NotificationWidgetProvider.requestUpdate(applicationContext)
        if (alert) postRecallAlert(rows.last(), certain)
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
            DownloadedMedia.takeAll(applicationContext)
        }
    }

    /** The action that answers the chat [row] is from, in the notification that shows it. */
    private fun answerTo(row: NotificationEntity): Notification.Action? {
        // The same chat may show here as well: that is not where this one came from.
        if (row.sourceDevice != null) return null
        val chat = try {
            showing().orEmpty().firstOrNull { sbn ->
                sbn.packageName == row.packageName &&
                    itemsOf(sbn).any { it.title == row.title && (it.text == row.content || it.time == row.timestamp) }
            }
        } catch (e: Exception) {
            null // Android took the listener away meanwhile.
        } ?: return null
        return chat.notification.actions.orEmpty().firstOrNull { action ->
            action.remoteInputs?.any { it.allowFreeFormInput } == true
        }
    }

    private fun prefs() = applicationContext.getSharedPreferences(PREFS, MODE_PRIVATE)

    private fun saveMemory() {
        prefs().edit().putString(PREF_CAPTURE_MEMORY, memory.encode()).apply()
    }

    private suspend fun reword(change: (String, List<CaptureMemory.Moment>) -> Map<CaptureMemory.Moment, CaptureMemory.Said>) =
        captureLock.withLock { if (memory.reword(change)) saveMemory() }

    override fun onNotificationRemoved(sbn: StatusBarNotification) {
        // We do not delete from archive when notification is removed. It is only
        // noted that it went away: what is posted next under its key is news.
        // (Pre-API-26 devices land here directly; they get no removal reason, so
        // the Recall Radar below simply never fires for them.)
        serviceScope.launch { captureLock.withLock { memory.removed(sbn.key, sbn.postTime) } }
    }

    /**
     * New feature A: "Recall Radar".
     *
     * The reason a notification disappears is the one signal Android gives us
     * about *why*. When the user swipes it away we get REASON_CANCEL / _CLICK;
     * when the posting app pulls it back itself we get REASON_APP_CANCEL - which
     * is exactly what a messaging app does the instant a sender deletes ("unsends")
     * the only message in it. That message text is already safe in our archive;
     * all that's missing is the fact that someone tried to take it back. (One of
     * several messages is noticed when the chat is posted again without it, see
     * [deletedSince].)
     *
     * Apps also cancel their own notifications for innocent reasons (you read the
     * chat on your laptop, the app cleans up), so this is a heuristic, not proof.
     * Five guards keep the false-positive rate sane, and the UI is worded as
     * "may have been deleted" rather than stating it as fact:
     *   1. the notification must have been withdrawn within [RECALL_WINDOW_MS] of
     *      being posted - a recall is near-instant, reading a chat usually isn't;
     *   2. it must look like a conversation (message category or a known sender),
     *      because that's the only place "unsend" exists;
     *   3. it must hold one message: several going at once is a chat being read;
     *   4. it must not be from the phone's SMS app: an SMS cannot be taken back,
     *      and one with a code in it is opened within the minute as a rule;
     *   5. this app must not have just sent the user to that one, where the chat
     *      is read next.
     */
    override fun onNotificationRemoved(
        sbn: StatusBarNotification,
        rankingMap: NotificationListenerService.RankingMap?,
        reason: Int
    ) {
        super.onNotificationRemoved(sbn, rankingMap, reason)

        if (sbn.packageName == applicationContext.packageName) return
        if (reason in OPENED_REASONS) noteOpened(sbn)
        if (reason != RECALL_REASON_APP_CANCEL && reason != RECALL_REASON_APP_CANCEL_ALL) return

        val withdrawnAt = System.currentTimeMillis()
        if (withdrawnAt - sbn.postTime > RECALL_WINDOW_MS) return
        if ((sbn.notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0) return
        if (isSmsApp(sbn.packageName)) return
        if (wasJustOpened(sbn.packageName)) return
        // The archive has no copy of what Android hid, so there is none to point to.
        if (isHiddenByAndroid(sbn.notification)) return

        serviceScope.launch {
            try {
                var row = captureLock.withLock { withdrawnRow(sbn) }
                if (row == null) {
                    // A phone coming back online can get a message and its deletion
                    // together: the message may still be on its way into the archive.
                    delay(RECALL_RETRY_MS)
                    row = captureLock.withLock { withdrawnRow(sbn) }
                }
                if (row == null || row.recalledAt != null || !isSomeonesMessage(row, sbn.notification)) return@launch

                database.notificationDao().markRecalled(row.id, withdrawnAt)
                val paused = database.appPreferenceDao().get(sbn.packageName)?.isPausedAt(withdrawnAt, withdrawnAt) == true
                announceRecall(listOf(row), sbn.packageName, certain = false, alert = !QuietHours.isNow(applicationContext) && !paused)
            } catch (e: Exception) {
                Log.e(TAG, "Error processing removal", e)
            }
        }
    }

    /** A chat app takes a chat's notification away when the chat is opened, and downloads its photos then. */
    private fun noteOpened(sbn: StatusBarNotification) {
        if ((sbn.notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0) return
        if (sbn.packageName !in DownloadedMedia.folders(applicationContext)) return
        val at = System.currentTimeMillis()
        serviceScope.launch {
            try {
                val rows = captureLock.withLock { memory.held(sbn.key, sbn.postTime).mapNotNull { rowOf(sbn, it) } }
                DownloadedMedia.opened(applicationContext, serviceScope, sbn.packageName, rows.filter { !it.isOwn }, at)
            } catch (e: Exception) {
                Log.e(TAG, "Error looking for the files of an opened chat", e)
            }
        }
    }

    /**
     * The archive row of a notification its app withdrew, if it held a single
     * message.
     *
     * Android leaves a chat's messages out of the notification it reports as
     * removed, so what it held is what this very post is remembered to have
     * held. One that was not taken (the app is snoozed) is not remembered.
     */
    private suspend fun withdrawnRow(sbn: StatusBarNotification): NotificationEntity? {
        val id = memory.held(sbn.key, sbn.postTime).singleOrNull() ?: return null
        rowOf(sbn, id)?.let { return it }
        if (CaptureMemory.Moment.of(id)?.isChat == true) return null

        // Posted again with the same words since it was stored.
        val (title, text) = extractTitleAndText(sbn.notification)
        return database.notificationDao().findLatestMatch(sbn.packageName, title, text)
            // Not one that said the same thing an hour ago.
            ?.takeIf { it.timestamp >= sbn.postTime - LATE_PICTURE_WINDOW_MS }
    }

    /**
     * Shared title/body extraction, used both when a notification arrives and,
     * for one that is not a chat, when it is withdrawn - the two must agree
     * exactly, or the Recall Radar would fail to find the row it stored moments
     * earlier.
     *
     * Merged from base.apk: MessagingStyle notifications (WhatsApp, Telegram,
     * Signal, ...) are handled by grabbing the actual last message rather than a
     * possibly stale summary line.
     *
     * Read as CharSequence: an app that styles its text (WhatsApp draws its own
     * emoji) would otherwise come out as null.
     */
    private fun extractTitleAndText(notification: Notification): Pair<String?, String?> {
        val extras = notification.extras
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()
        var text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()

        lastMessageBundle(notification)?.getCharSequence(MESSAGE_KEY_TEXT)?.toString()?.let { msgText ->
            if (msgText.isNotBlank()) text = msgText
        }

        if (text.isNullOrBlank()) {
            text = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()
        }
        if (text.isNullOrBlank()) {
            text = extras.getCharSequence(Notification.EXTRA_SUMMARY_TEXT)?.toString()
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

    /** What [sbn] holds: the messages of its chat, oldest first, or itself as one item. */
    private fun itemsOf(sbn: StatusBarNotification): List<Item> {
        if (isHiddenByAndroid(sbn.notification)) return listOf(hiddenNotification(sbn))
        return chatMessages(sbn.notification, sbn.postTime)
            .ifEmpty { listOfNotNull(wholeNotification(sbn.notification, sbn.postTime)) }
    }

    /**
     * Whether Android took the text out before handing [notification] over. From
     * Android 15 on it does that to a message with a verification code in it, for
     * every listener it does not trust: what arrives says "Sensitive notification
     * content hidden" in the phone's language. Android 16 only looks at the SMS
     * app; the first Android 15 looked at every chat app.
     */
    private fun isHiddenByAndroid(notification: Notification): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.VANILLA_ICE_CREAM) return false
        val system = Resources.getSystem()
        @SuppressLint("DiscouragedApi") // not public, and there is no other way to know
        val id = system.getIdentifier("redacted_notification_message", "string", "android")
        if (id == 0) return false
        val text = notification.extras.getCharSequence(Notification.EXTRA_TEXT)?.toString() ?: return false
        if (text == system.getString(id)) return true
        // This app can have a language of its own, which its resources follow; Android writes in the phone's.
        val phone = getSystemService(LocaleManager::class.java)?.systemLocales ?: return false
        if (phone == system.configuration.locales) return false
        return text == createConfigurationContext(Configuration().apply { setLocales(phone) }).getString(id)
    }

    /**
     * One notification Android hid (see [isHiddenByAndroid]), under its app's
     * name. It comes as a chat message stamped with the moment it is read, so
     * taken as a message it would be a new one at every catch-up. The time the
     * app gave the notification is still there, and stays the same when the app
     * posts it again, as the SMS app does after a restart of the phone.
     */
    private fun hiddenNotification(sbn: StatusBarNotification): Item {
        val text = sbn.notification.extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()
        val app = AppCatalog(applicationContext).label(sbn.packageName)
        val sent = sbn.notification.`when`.takeIf { it in 1..sbn.postTime }
        val time = sent ?: sbn.postTime
        return Item(
            id = CaptureMemory.plainId(time, null, text),
            chat = app,
            title = app,
            text = text,
            time = time,
            ownTime = sent != null,
            sender = null,
            bundle = null,
            hasPicture = false,
            newest = true,
            isHidden = true,
        )
    }

    /** A notification that is not a chat, as one item; null when it says nothing. */
    private fun wholeNotification(notification: Notification, postTime: Long): Item? {
        val (title, text) = extractTitleAndText(notification)
        if (title.isNullOrBlank() && text.isNullOrBlank()) return null
        return Item(
            id = if (showsProgress(notification)) CaptureMemory.progressId(postTime, title, text)
            else CaptureMemory.plainId(postTime, title, text),
            chat = chatOf(notification),
            title = title,
            text = text,
            time = postTime,
            ownTime = false,
            sender = null,
            bundle = null,
            hasPicture = imageStore.hasPicture(notification),
            newest = true,
        )
    }

    /** The chat, or for anything that is not one the title, that [notification] goes by. */
    private fun chatOf(notification: Notification): String? =
        namedConversation(notification) ?: ChatTitle.withoutCount(notification.extras.getCharSequence(Notification.EXTRA_TITLE))

    /** The conversation's name, where the app gives one: for groups, as a rule. */
    private fun namedConversation(notification: Notification): String? = ChatTitle.conversation(
        notification.extras.getCharSequence(Notification.EXTRA_CONVERSATION_TITLE),
        bareCounts = Build.VERSION.SDK_INT < Build.VERSION_CODES.P,
    )

    /**
     * Every message of a chat notification (MessagingStyle), oldest first;
     * empty for any other notification. The newest keeps the text the listener
     * has always used for it, with its fallbacks.
     */
    private fun chatMessages(notification: Notification, postTime: Long): List<Item> {
        val extras = notification.extras
        if (!extras.containsKey(Notification.EXTRA_MESSAGES)) return emptyList()
        val bundles = extras.getParcelableArray(Notification.EXTRA_MESSAGES)
            ?.mapNotNull { it as? Bundle }
            .orEmpty()
        val (title, newestText) = extractTitleAndText(notification)
        val conversation = namedConversation(notification)
        val chat = chatOf(notification)
        val alike = HashMap<String, Int>()
        var previous: Item? = null
        return bundles.mapIndexed { index, bundle ->
            val newest = index == bundles.lastIndex
            val hasPicture = imageStore.isPicture(bundle)
            // A photo or sticker sent without a word is a message too.
            val ownText = bundle.getCharSequence(MESSAGE_KEY_TEXT)?.toString()
                .let { if (it.isNullOrBlank() && hasPicture) ArchiveMatch.PICTURE_TEXT else it }
            val time = bundle.getLong(MESSAGE_KEY_TIME)
            val sender = senderOf(bundle)
            val messageId = CaptureMemory.messageId(time, ownText)
            // Telegram gives a photo its caption as text, and then the caption
            // once more as a message of its own.
            val isCaption = !hasPicture && previous?.let {
                it.hasPicture && it.ownTime && it.time == time && it.sender == sender &&
                    ArchiveMatch.repeatsCaption(it.text, ownText)
            } == true
            val nth = if (isCaption) 1 else (alike[messageId] ?: 0) + 1
            if (!isCaption) alike[messageId] = nth
            Item(
                id = if (isCaption) CaptureMemory.captionId(messageId)
                else CaptureMemory.messageId(time, ownText, nth),
                chat = chat,
                title = ChatTitle.of(title, conversation, sender),
                text = if (newest && ownText.isNullOrBlank()) newestText else ownText,
                time = if (time > 0) time else postTime,
                ownTime = time > 0,
                sender = sender,
                hasSender = SENDER_KEYS.any { bundle.containsKey(it) },
                bundle = bundle,
                hasPicture = hasPicture,
                newest = newest,
                nth = nth,
                isCaption = isCaption,
            ).also { previous = it }
        }
    }

    /** The newest message is kept if it has as much as a title, an earlier one when it has text. */
    private fun worthStoring(message: Item): Boolean =
        !message.text.isNullOrBlank() || message.newest && !message.title.isNullOrBlank()

    /**
     * The name of whoever wrote [message], if it has one. Newer apps put a
     * [Person] under "sender_person"; older ones put a plain CharSequence under
     * "sender".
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
        var id: String,
        /** What the chat is called, whoever wrote this message in it. */
        val chat: String?,
        val title: String?,
        val text: String?,
        val time: Long,
        /** [time] is the message's own, not when the notification was posted. */
        val ownTime: Boolean,
        val sender: String?,
        /**
         * Somebody is given as its sender, if only without a name, as Telegram
         * does now and then. Android has none for what the phone's owner wrote.
         */
        val hasSender: Boolean = false,
        /** The chat message itself; null for a whole notification. */
        val bundle: Bundle?,
        val hasPicture: Boolean,
        val newest: Boolean,
        /** Its place among the chat's messages of the same moment and text, from 1. */
        val nth: Int = 1,
        /** It repeats the caption of the photo before it, and is not kept on its own. */
        val isCaption: Boolean = false,
        /** Android took its text out (see [isHiddenByAndroid]). */
        val isHidden: Boolean = false,
    )

    private class Saved(val id: Long, val entity: NotificationEntity, val item: Item)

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

    /** Photo vault switch, Settings > Photos. On by default. */
    private fun photoCaptureEnabled(): Boolean =
        applicationContext.getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
            .getBoolean(PREF_CAPTURE_PHOTOS, true)

    /**
     * New feature: post a local notification immediately when a verification code or
     * a Keyword Radar match is captured, so the user doesn't have to open the app to
     * notice. Opt-out via Settings > Instant Alerts (defaults to on). Tapping it
     * opens the notification itself, kept as [rowId].
     */
    private fun postInstantAlert(row: NotificationEntity, rowId: Long) {
        val prefs = applicationContext.getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
        val alertsEnabled = prefs.getBoolean("instant_alerts_enabled", true)
        if (!alertsEnabled) return

        val alertTitle = getString(
            if (row.isOtp) R.string.alert_code_title else R.string.alert_priority_title
        )
        // What it may say (see InstantAlertPlan): with the vault on, neither
        // the code nor the title, and no "Copy code" button.
        val plan = InstantAlertPlan.capture(row.isOtp, row.title, row.extractedCode, HiddenApps.isQuiet(applicationContext, row.packageName))
        val alertText = when (val body = plan.body) {
            is InstantAlertPlan.Body.Code -> getString(R.string.alert_code_body, body.code)
            is InstantAlertPlan.Body.Text -> body.text
            InstantAlertPlan.Body.Locked -> getString(R.string.alert_locked_body)
            InstantAlertPlan.Body.Fallback -> getString(R.string.alert_fallback_body)
        }
        // Unique-ish ID per app so alerts from different apps don't overwrite each other
        val notificationId = row.packageName.hashCode()

        val builder = (if (row.isOtp) AlertChannel.CODES else AlertChannel.ALERTS).builder(applicationContext)
            .setContentTitle(alertTitle)
            .setContentText(alertText)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .about(rowId)
            .setContentIntent(OpenRequest.pendingIntent(applicationContext, notificationId, rowId))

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
     * the archive, where the message survives: tapping the alert opens it.
     * Unless it is [certain] that the sender deleted it, the alert says "may
     * have been".
     */
    private fun postRecallAlert(row: NotificationEntity, certain: Boolean) {
        val prefs = applicationContext.getSharedPreferences("notification_keeper_prefs", MODE_PRIVATE)
        if (!prefs.getBoolean("instant_alerts_enabled", true)) return
        val notificationId = "recall_${row.packageName}".hashCode()

        val notification = AlertChannel.ALERTS.builder(applicationContext)
            .setContentTitle(
                getString(if (certain) R.string.recall_alert_title else R.string.recall_maybe_title)
            )
            .setContentText(
                // Who deleted it - unless the vault is on (see InstantAlertPlan).
                when (val body = InstantAlertPlan.recall(row.messagingUser ?: row.title, HiddenApps.isQuiet(applicationContext, row.packageName))) {
                    is InstantAlertPlan.Body.Text -> getString(
                        if (certain) R.string.recall_alert_body else R.string.recall_maybe_body, body.text
                    )
                    else -> getString(
                        if (certain) R.string.recall_alert_body_generic else R.string.recall_maybe_body_generic
                    )
                }
            )
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(OpenRequest.pendingIntent(applicationContext, notificationId, row.id))
            .build()

        try {
            val manager = getSystemService(NotificationManager::class.java)
            manager?.notify(notificationId, notification)
        } catch (e: SecurityException) {
            Log.w("NotificationListener", "Could not post recall alert: ${e.message}")
        }
    }

    companion object {
        /** True while Android is delivering notifications to this listener. */
        @Volatile
        var connected = false
            private set

        /** The listener Android is delivering to right now, if any. */
        @Volatile
        internal var instance: NotificationListener? = null

        /** The one there is, whether or not Android is delivering to it: it has the memory. */
        @Volatile
        private var alive: NotificationListener? = null

        /** [CaptureMemory.reword], for the listener's memory, or the saved one when there is no listener. */
        internal suspend fun reword(
            context: Context,
            change: (key: String, said: List<CaptureMemory.Moment>) -> Map<CaptureMemory.Moment, CaptureMemory.Said>,
        ) {
            alive?.let { return it.reword(change) }
            val prefs = context.getSharedPreferences(PREFS, MODE_PRIVATE)
            val memory = CaptureMemory.decode(prefs.getString(PREF_CAPTURE_MEMORY, null))
            if (memory.reword(change)) prefs.edit().putString(PREF_CAPTURE_MEMORY, memory.encode()).commit()
            // One that started meanwhile may have read what was there before.
            alive?.reword(change)
        }

        /** When this app last sent the user to another one, by package. */
        private val opened = ConcurrentHashMap<String, Long>()

        /** The user goes to [packageName] from here: what it clears away next was read, not deleted. */
        fun onAppOpened(packageName: String) {
            opened[packageName] = SystemClock.elapsedRealtime()
        }

        private fun wasJustOpened(packageName: String): Boolean =
            opened[packageName]?.let { SystemClock.elapsedRealtime() - it < RECALL_WINDOW_MS } ?: false

        /**
         * Takes what is in the shade and not archived yet, if Android is
         * delivering right now: for when the app comes back to the front, after a
         * stretch in the background where it may have been frozen or stopped.
         */
        fun catchUp() {
            instance?.catchUpOnShade()
        }

        /** Whether the notification [row] came with is still there and takes an answer. */
        fun canReply(row: NotificationEntity): Boolean = instance?.answerTo(row) != null

        /** Answers [row] through its notification, as typing there does. False when it is gone. */
        fun reply(context: Context, row: NotificationEntity, text: String): Boolean {
            val action = instance?.answerTo(row) ?: return false
            val inputs = action.remoteInputs
            val results = Bundle().apply {
                inputs.filter { it.allowFreeFormInput }.forEach { putCharSequence(it.resultKey, text) }
            }
            val intent = Intent().addFlags(Intent.FLAG_RECEIVER_FOREGROUND)
            RemoteInput.addResultsToIntent(inputs, intent, results)
            return try {
                action.actionIntent.send(context, 0, intent)
                true
            } catch (e: PendingIntent.CanceledException) {
                false
            }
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

        /** Added to a notification's key for the posts of it that Android hid. */
        private const val HIDDEN_KEY = "|hidden"

        /** What was already taken from each notification (CaptureMemory.encode). */
        private const val PREF_CAPTURE_MEMORY = "capture_memory"

        /** SharedPreferences key for the photo vault switch (read by MainActivity too). */
        const val PREF_CAPTURE_PHOTOS = "capture_photos_enabled"

        // Notification.MessagingStyle.Message bundle keys for the text and timestamp.
        private const val MESSAGE_KEY_TEXT = "text"
        private const val MESSAGE_KEY_TIME = "time"

        // Under one of these a message says who wrote it: the last one from apps
        // built with AndroidX, on Android 8 and older.
        private val SENDER_KEYS = listOf("sender", "sender_person", "person")

        // NotificationListenerService.REASON_APP_CANCEL / _ALL. Spelled out as
        // literals so the Recall Radar compiles and links on the API 21+ range
        // this app supports - the constants themselves only exist from API 26,
        // which is also the first version that reports a removal reason at all.
        private const val RECALL_REASON_APP_CANCEL = 8
        private const val RECALL_REASON_APP_CANCEL_ALL = 9

        /** The same two, and REASON_CLICK. */
        private val OPENED_REASONS = setOf(1, RECALL_REASON_APP_CANCEL, RECALL_REASON_APP_CANCEL_ALL)

        // How soon after posting a withdrawal still counts as a "recall".
        // Deleting a message you just sent happens in seconds; an app clearing a
        // notification because you read the chat elsewhere usually takes longer.
        private const val RECALL_WINDOW_MS = 60_000L

        /** How long a withdrawn message gets to reach the archive before it is looked up again. */
        private const val RECALL_RETRY_MS = 1_500L

        /** The same title and text again within this time is the same notification. */
        private const val DUPLICATE_WINDOW_MS = 2_000L

        /** ... and within this time when it comes back with the picture it lacked. */
        private const val LATE_PICTURE_WINDOW_MS = 30_000L

        /**
         * How many wordings of one progress bar are remembered. It goes back and
         * forth between a few ("MB/s", "KB/s"), and each is kept once.
         */
        private const val PROGRESS_LINES = 20
    }
}
