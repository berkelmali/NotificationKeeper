package com.example.notification_keeper.data.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import androidx.room.Transaction
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.data.restore.KeptKey

@Dao
interface NotificationDao {
    // The archive also holds what a paired phone sent (sourceDevice). Both phones may
    // have the same chat: whatever recognises a message of this phone's own, to tell
    // a repeat, an edit or a deletion, or to find its file, must not take one of those
    // for it. Hence "sourceDevice IS NULL" in those queries.

    @Insert
    suspend fun insert(notification: NotificationEntity): Long

    // Photo vault: the picture is attached after the row exists, so a slow or
    // failing image read can never lose the message itself. Returns 0 when there
    // is no such row (any more), or it has a picture already.
    @Query("UPDATE notifications SET imagePath = :path WHERE id = :id AND imagePath IS NULL")
    suspend fun attachImage(id: Long, path: String): Int

    // The same for a video, a voice message or a document.
    @Query(
        "UPDATE notifications SET attachmentPath = :path, attachmentType = :type, attachmentName = :name " +
        "WHERE id = :id AND attachmentPath IS NULL"
    )
    suspend fun attachFile(id: Long, path: String, type: String, name: String?): Int

    /** What a photo taken from the chat app's folder is called there, so that it is not taken twice. */
    @Query("UPDATE notifications SET attachmentName = :name WHERE id = :id")
    suspend fun nameFile(id: Long, name: String)

    @Query("SELECT attachmentName FROM notifications WHERE packageName = :packageName AND sourceDevice IS NULL AND timestamp >= :since AND attachmentName IS NOT NULL")
    suspend fun getFileNames(packageName: String, since: Long): List<String>

    // Messages whose picture came with the notification. The chat app downloads it
    // as well, and that file is no other message's.
    @Query(
        "SELECT * FROM notifications WHERE packageName = :packageName AND sourceDevice IS NULL AND timestamp >= :since AND isOwn = 0 " +
        "AND imagePath IS NOT NULL AND attachmentPath IS NULL AND attachmentName IS NULL ORDER BY timestamp"
    )
    suspend fun getWithUnnamedPicture(packageName: String, since: Long): List<NotificationEntity>

    // Messages that may have brought something that is not kept (yet).
    @Query(
        "SELECT * FROM notifications WHERE packageName = :packageName AND sourceDevice IS NULL AND timestamp >= :since AND isOwn = 0 " +
        "AND imagePath IS NULL AND attachmentPath IS NULL ORDER BY timestamp"
    )
    suspend fun getWithoutFile(packageName: String, since: Long): List<NotificationEntity>

    // What may go when room is short, oldest first (see KeptFiles.makeRoom).
    @Query(
        "SELECT * FROM notifications WHERE (imagePath IS NOT NULL OR attachmentPath IS NOT NULL) " +
        "AND isStarred = 0 AND recalledAt IS NULL ORDER BY timestamp"
    )
    suspend fun getRemovableFiles(): List<NotificationEntity>

    @Query("SELECT * FROM notifications WHERE id IN (:ids)")
    suspend fun getPart(ids: List<Long>): List<NotificationEntity>

    @Transaction
    suspend fun getByIds(ids: List<Long>): List<NotificationEntity> = ids.chunked(500).flatMap { getPart(it) }

    @Query("UPDATE notifications SET imagePath = NULL, attachmentPath = NULL, attachmentType = NULL WHERE id IN (:ids)")
    suspend fun clearPart(ids: List<Long>)

    /** The files are gone, the messages stay. The name stays too, or the file would be taken again. */
    @Transaction
    suspend fun clearFiles(ids: List<Long>) {
        for (part in ids.chunked(500)) clearPart(part)
    }

    @Query("SELECT * FROM notifications WHERE extractedCode IS NOT NULL AND codeShredded = 0 AND timestamp >= :since AND packageName NOT IN (:hidden) ORDER BY timestamp DESC LIMIT 1")
    suspend fun getLastCode(since: Long, hidden: Set<String> = emptySet()): NotificationEntity?

    @Query("SELECT * FROM notifications WHERE packageName = :packageName AND (imagePath IS NOT NULL OR attachmentPath IS NOT NULL)")
    suspend fun getFilesFrom(packageName: String): List<NotificationEntity>

    @Query("DELETE FROM notifications WHERE packageName = :packageName")
    suspend fun deleteFrom(packageName: String)

    // Reminders and digests (see Planner).
    @Query("UPDATE notifications SET remindAt = :at WHERE id = :id")
    suspend fun setReminder(id: Long, at: Long?)

    @Query("SELECT * FROM notifications WHERE remindAt <= :now ORDER BY remindAt")
    suspend fun getDueReminders(now: Long): List<NotificationEntity>

    @Query("SELECT MIN(remindAt) FROM notifications WHERE remindAt > :after")
    suspend fun getNextReminder(after: Long): Long?

    @Query("SELECT * FROM notifications WHERE digestAt = 0 ORDER BY timestamp")
    suspend fun getHeld(): List<NotificationEntity>

    @Query("UPDATE notifications SET digestAt = :now WHERE digestAt = 0")
    suspend fun closeDigest(now: Long)

    // New feature: bulk insert, used when restoring from a backup file
    @Insert
    suspend fun insertAll(notifications: List<NotificationEntity>): List<Long>

    // For the automatic backup, which never has the whole archive in memory.
    @Query("SELECT * FROM notifications WHERE id > :last ORDER BY id LIMIT :limit")
    suspend fun getPageAfter(last: Long, limit: Int): List<NotificationEntity>

    @Query("SELECT * FROM notifications ORDER BY timestamp DESC")
    suspend fun getAll(): List<NotificationEntity>

    /** Those the screen shows first, while the rest is read with [getPageAfter]. */
    @Query("SELECT * FROM notifications ORDER BY timestamp DESC, id DESC LIMIT :limit")
    suspend fun getNewest(limit: Int): List<NotificationEntity>

    // Home screen widget only ever shows a handful of rows - fetching just those
    // beats loading the whole archive into memory on every widget refresh. It is
    // about what arrived, so not about what the owner answered.
    @Query("SELECT * FROM notifications WHERE isOwn = 0 AND packageName NOT IN (:hidden) ORDER BY timestamp DESC LIMIT :limit")
    suspend fun getRecent(limit: Int, hidden: Set<String> = emptySet()): List<NotificationEntity>

    @Query("SELECT * FROM notifications WHERE packageName = :packageName ORDER BY timestamp DESC")
    suspend fun getByApp(packageName: String): List<NotificationEntity>

    @Query("SELECT * FROM notifications WHERE id = :id LIMIT 1")
    suspend fun getById(id: Long): NotificationEntity?

    // Check if a similar notification exists within the given time range
    // IS, not =: a notification without a title (or text) has NULL there, and in
    // SQL NULL = NULL is never true, so its re-posts were never seen as duplicates.
    @Query("SELECT * FROM notifications WHERE packageName = :packageName AND sourceDevice IS NULL AND title IS :title AND content IS :content AND timestamp > :timestampLimit LIMIT 1")
    suspend fun findDuplicate(packageName: String, title: String?, content: String?, timestampLimit: Long): NotificationEntity?

    // Everything an app said at one moment, in the order it was kept; two people
    // can write in the same second, and chat apps keep time no finer than that.
    @Query("SELECT * FROM notifications WHERE packageName = :packageName AND sourceDevice IS NULL AND timestamp = :timestamp ORDER BY id")
    suspend fun getAtMoment(packageName: String, timestamp: Long): List<NotificationEntity>

    @Query("SELECT * FROM notifications WHERE packageName = :packageName AND sourceDevice IS NULL AND timestamp BETWEEN :from AND :to ORDER BY id")
    suspend fun getBetween(packageName: String, from: Long, to: Long): List<NotificationEntity>

    @Query("SELECT DISTINCT packageName FROM notifications WHERE codeShredded = 1 AND sourceDevice IS NULL")
    suspend fun getAppsWithShreddedCodes(): List<String>

    // The notification a picture that loaded late belongs to: the same title and
    // text, posted a moment ago without one.
    @Query(
        "SELECT * FROM notifications WHERE packageName = :packageName AND sourceDevice IS NULL AND title IS :title " +
        "AND content IS :content AND timestamp > :since AND imagePath IS NULL ORDER BY timestamp DESC LIMIT 1"
    )
    suspend fun findWithoutPicture(packageName: String, title: String?, content: String?, since: Long): NotificationEntity?

    // The sender edited a message. Only what an edit changes, so that a star or a
    // photo added meanwhile stays.
    @Query(
        "UPDATE notifications SET content = :content, earlierText = :earlierText, timestamp = :timestamp, " +
        "isOtp = :isOtp, extractedCode = :extractedCode, codeShredded = :codeShredded, " +
        "isPriorityFlagged = :isPriorityFlagged WHERE id = :id"
    )
    suspend fun updateEdited(
        id: Long,
        content: String?,
        earlierText: String?,
        timestamp: Long,
        isOtp: Boolean,
        extractedCode: String?,
        codeShredded: Boolean,
        isPriorityFlagged: Boolean,
    )

    // Whether an app says who writes. Then a message without a name in it is the
    // phone owner's own.
    @Query(
        "SELECT EXISTS(SELECT 1 FROM notifications WHERE packageName = :packageName AND sourceDevice IS NULL " +
        "AND messagingUser IS NOT NULL AND messagingUser IS NOT :owner)"
    )
    suspend fun namesSenders(packageName: String, owner: String?): Boolean

    // The numbers of Statistics leave out the apps the user hides (see HiddenApps).
    @Query("SELECT COUNT(*) FROM notifications WHERE packageName NOT IN (:hidden)")
    suspend fun getCount(hidden: Set<String> = emptySet()): Int

    @Query("SELECT COUNT(*) FROM notifications WHERE timestamp >= :startOfDay AND packageName NOT IN (:hidden)")
    suspend fun getTodayCount(startOfDay: Long, hidden: Set<String> = emptySet()): Int

    @Query("SELECT COUNT(*) FROM notifications WHERE timestamp >= :startOfWeek AND packageName NOT IN (:hidden)")
    suspend fun getWeekCount(startOfWeek: Long, hidden: Set<String> = emptySet()): Int

    @Query("SELECT packageName, COUNT(*) as count FROM notifications WHERE packageName NOT IN (:hidden) GROUP BY packageName ORDER BY count DESC")
    suspend fun getCountByApp(hidden: Set<String> = emptySet()): List<AppNotificationCount>

    @Query("SELECT COUNT(*) FROM notifications WHERE timestamp BETWEEN :start AND :end AND packageName NOT IN (:hidden)")
    suspend fun countBetween(start: Long, end: Long, hidden: Set<String> = emptySet()): Int

    @Query("DELETE FROM notifications WHERE id = :id")
    suspend fun deleteById(id: Long)

    // Starred means "keep this": cleanup, automatic or by hand, leaves those
    // rows alone, and what somebody is still to be reminded of. The query below
    // for their photos and files must match, or a starred notification
    // would keep its text and lose its photo.
    @Query("DELETE FROM notifications WHERE timestamp < :timestamp AND isStarred = 0 AND remindAt IS NULL")
    suspend fun deleteOlderThan(timestamp: Long): Int

    @Query(
        "SELECT * FROM notifications WHERE timestamp < :timestamp AND isStarred = 0 AND remindAt IS NULL " +
        "AND (imagePath IS NOT NULL OR attachmentPath IS NOT NULL)"
    )
    suspend fun getOlderThanWithFiles(timestamp: Long): List<NotificationEntity>

    // The same two for the daily cleanup, which goes app by app where the user
    // chose so: one app, and all but those that have a time of their own.
    @Query("DELETE FROM notifications WHERE packageName = :packageName AND timestamp < :timestamp AND isStarred = 0 AND remindAt IS NULL")
    suspend fun deleteOlderThanOf(packageName: String, timestamp: Long): Int

    @Query(
        "SELECT * FROM notifications WHERE packageName = :packageName AND timestamp < :timestamp AND isStarred = 0 AND remindAt IS NULL " +
        "AND (imagePath IS NOT NULL OR attachmentPath IS NOT NULL)"
    )
    suspend fun getOlderThanWithFilesOf(packageName: String, timestamp: Long): List<NotificationEntity>

    @Query("DELETE FROM notifications WHERE packageName NOT IN (:except) AND timestamp < :timestamp AND isStarred = 0 AND remindAt IS NULL")
    suspend fun deleteOlderThanExcept(except: List<String>, timestamp: Long): Int

    @Query(
        "SELECT * FROM notifications WHERE packageName NOT IN (:except) AND timestamp < :timestamp AND isStarred = 0 AND remindAt IS NULL " +
        "AND (imagePath IS NOT NULL OR attachmentPath IS NOT NULL)"
    )
    suspend fun getOlderThanWithFilesExcept(except: List<String>, timestamp: Long): List<NotificationEntity>

    // What a restore needs to recognise rows that are already here - only the
    // columns of the key, only in the backup's time span.
    @Query("SELECT id, packageName, timestamp, title, content, sourceDevice FROM notifications WHERE timestamp BETWEEN :start AND :end ORDER BY id")
    suspend fun getKeysBetween(start: Long, end: Long): List<KeptKey>

    @Query("SELECT * FROM notifications WHERE earlierText IS NOT NULL AND timestamp BETWEEN :start AND :end")
    suspend fun getEditedBetween(start: Long, end: Long): List<NotificationEntity>

    @Query("DELETE FROM notifications")
    suspend fun deleteAll()

    // "Delete all photos and files" keeps every notification.
    @Query(
        "UPDATE notifications SET imagePath = NULL, attachmentPath = NULL, attachmentType = NULL " +
        "WHERE imagePath IS NOT NULL OR attachmentPath IS NOT NULL"
    )
    suspend fun clearAllFiles()

    @Query("UPDATE notifications SET isStarred = :isStarred WHERE id = :id")
    suspend fun updateStarred(id: Long, isStarred: Boolean)

    @Query("UPDATE notifications SET isRead = :isRead WHERE id IN (:ids)")
    suspend fun updateRead(ids: List<Long>, isRead: Boolean)

    // One message, a whole chat or the whole archive, in one step. In parts,
    // because SQLite takes at most 999 values in a statement before Android 12.
    @Transaction
    suspend fun setRead(ids: List<Long>, isRead: Boolean) {
        for (part in ids.chunked(500)) updateRead(part, isRead)
    }

    // Feature 3: Update tags
    @Query("UPDATE notifications SET tags = :tags WHERE id = :id")
    suspend fun updateTags(id: Long, tags: String?)

    // Feature 2: Get hourly distribution for today
    @Query("SELECT * FROM notifications WHERE timestamp >= :startOfDay AND packageName NOT IN (:hidden) ORDER BY timestamp ASC")
    suspend fun getTodayNotifications(startOfDay: Long, hidden: Set<String> = emptySet()): List<NotificationEntity>

    // --- Merged from base.apk (com.example.fluter) ---

    // Recent Codes widget: most recent notifications with a detected OTP/verification code
    @Query("SELECT * FROM notifications WHERE isOtp = 1 AND isOwn = 0 ORDER BY timestamp DESC LIMIT :limit")
    suspend fun getRecentOtpCodes(limit: Int = 20): List<NotificationEntity>

    // Keyword Radar: notifications flagged as priority by the user's keyword list
    @Query("SELECT * FROM notifications WHERE isPriorityFlagged = 1 ORDER BY timestamp DESC")
    suspend fun getPriorityFlagged(): List<NotificationEntity>

    // Date-range search (new feature, see feature #1 in the merge changelog)
    @Query(
        "SELECT * FROM notifications WHERE timestamp BETWEEN :start AND :end " +
        "AND (title LIKE '%' || :query || '%' OR content LIKE '%' || :query || '%' OR tags LIKE '%' || :query || '%') " +
        "ORDER BY timestamp DESC"
    )
    suspend fun searchWithDateRange(query: String, start: Long, end: Long): List<NotificationEntity>

    // --- New feature A: Recall Radar ---

    // Finds the row we stored for a notification that has just been withdrawn.
    // `IS` (not `=`) is deliberate: it is SQLite's null-safe comparison, and both
    // title and content are legitimately null for some notifications.
    @Query(
        "SELECT * FROM notifications WHERE packageName = :packageName AND sourceDevice IS NULL " +
        "AND title IS :title AND content IS :content ORDER BY timestamp DESC LIMIT 1"
    )
    suspend fun findLatestMatch(packageName: String, title: String?, content: String?): NotificationEntity?

    @Query("UPDATE notifications SET recalledAt = :recalledAt WHERE id = :id")
    suspend fun markRecalled(id: Long, recalledAt: Long)

    @Query("SELECT COUNT(*) FROM notifications WHERE recalledAt >= :since AND packageName NOT IN (:hidden)")
    suspend fun getRecalledCountSince(since: Long, hidden: Set<String> = emptySet()): Int

    // --- New feature B: Code Shredder ---

    // Captured codes that are older than the user's shred window and haven't
    // been wiped yet.
    @Query("SELECT * FROM notifications WHERE isOtp = 1 AND codeShredded = 0 AND timestamp < :cutoff")
    suspend fun getShreddableCodes(cutoff: Long): List<NotificationEntity>

    // Wipes a code in place. The row itself is kept (so the archive still shows
    // "a code arrived from X at Y"), only the digits are destroyed.
    @Query(
        "UPDATE notifications SET extractedCode = NULL, title = :title, content = :content, " +
        "earlierText = :earlierText, codeShredded = 1 WHERE id = :id"
    )
    suspend fun shredCode(id: Long, title: String?, content: String?, earlierText: String?)
}

data class AppNotificationCount(
    val packageName: String,
    val count: Int
)
