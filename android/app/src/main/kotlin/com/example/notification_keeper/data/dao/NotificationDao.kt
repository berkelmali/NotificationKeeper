package com.example.notification_keeper.data.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.data.restore.NotificationKey

@Dao
interface NotificationDao {
    @Insert
    suspend fun insert(notification: NotificationEntity): Long

    // Photo vault: the picture is attached after the row exists, so a slow or
    // failing image read can never lose the message itself.
    @Query("UPDATE notifications SET imagePath = :path WHERE id = :id")
    suspend fun updateImagePath(id: Long, path: String)

    // New feature: bulk insert, used when restoring from a backup file
    @Insert
    suspend fun insertAll(notifications: List<NotificationEntity>)

    @Query("SELECT * FROM notifications ORDER BY timestamp DESC")
    suspend fun getAll(): List<NotificationEntity>

    // Home screen widget only ever shows a handful of rows - fetching just those
    // beats loading the whole archive into memory on every widget refresh.
    @Query("SELECT * FROM notifications ORDER BY timestamp DESC LIMIT :limit")
    suspend fun getRecent(limit: Int): List<NotificationEntity>

    @Query("SELECT * FROM notifications WHERE packageName = :packageName ORDER BY timestamp DESC")
    suspend fun getByApp(packageName: String): List<NotificationEntity>

    @Query("SELECT * FROM notifications WHERE id = :id LIMIT 1")
    suspend fun getById(id: Long): NotificationEntity?

    // Check if a similar notification exists within the given time range
    // IS, not =: a notification without a title (or text) has NULL there, and in
    // SQL NULL = NULL is never true, so its re-posts were never seen as duplicates.
    @Query("SELECT * FROM notifications WHERE packageName = :packageName AND title IS :title AND content IS :content AND timestamp > :timestampLimit LIMIT 1")
    suspend fun findDuplicate(packageName: String, title: String?, content: String?, timestampLimit: Long): NotificationEntity?

    // The same message is already kept: same app, same moment, and the same text -
    // or a text shredded since (a used code must not come back). Ignores the title,
    // which chat apps change as messages pile up ("Ayşe" -> "Ayşe (2 messages)").
    @Query("SELECT id FROM notifications WHERE packageName = :packageName AND timestamp = :timestamp AND (content IS :content OR codeShredded = 1) LIMIT 1")
    suspend fun findSameMoment(packageName: String, timestamp: Long, content: String?): Long?

    @Query("SELECT COUNT(*) FROM notifications")
    suspend fun getCount(): Int

    @Query("SELECT COUNT(*) FROM notifications WHERE timestamp >= :startOfDay")
    suspend fun getTodayCount(startOfDay: Long): Int

    @Query("SELECT COUNT(*) FROM notifications WHERE timestamp >= :startOfWeek")
    suspend fun getWeekCount(startOfWeek: Long): Int

    @Query("SELECT packageName, COUNT(*) as count FROM notifications GROUP BY packageName ORDER BY count DESC")
    suspend fun getCountByApp(): List<AppNotificationCount>

    @Query("SELECT * FROM notifications WHERE timestamp BETWEEN :start AND :end ORDER BY timestamp DESC")
    suspend fun getBetween(start: Long, end: Long): List<NotificationEntity>

    @Query("DELETE FROM notifications WHERE id = :id")
    suspend fun deleteById(id: Long)

    // Starred means "keep this": cleanup, automatic or by hand, leaves those
    // rows alone. The image query below must match, or a starred notification
    // would keep its text and lose its photo.
    @Query("DELETE FROM notifications WHERE timestamp < :timestamp AND isStarred = 0")
    suspend fun deleteOlderThan(timestamp: Long)

    // New feature: needed so RetentionWorker can delete orphaned image files
    // for notifications it's about to remove (see imagePath on NotificationEntity)
    @Query("SELECT * FROM notifications WHERE timestamp < :timestamp AND isStarred = 0 AND imagePath IS NOT NULL")
    suspend fun getOlderThanWithImages(timestamp: Long): List<NotificationEntity>

    // What a restore needs to recognise rows that are already here - only the
    // columns of the key, only in the backup's time span.
    @Query("SELECT packageName, timestamp, title, content FROM notifications WHERE timestamp BETWEEN :start AND :end")
    suspend fun getKeysBetween(start: Long, end: Long): List<NotificationKey>

    @Query("DELETE FROM notifications")
    suspend fun deleteAll()

    // Photo vault: "delete all photos" keeps every notification, only the pictures go.
    @Query("UPDATE notifications SET imagePath = NULL WHERE imagePath IS NOT NULL")
    suspend fun clearAllImagePaths()

    @Query("UPDATE notifications SET isStarred = :isStarred WHERE id = :id")
    suspend fun updateStarred(id: Long, isStarred: Boolean)

    @Query("UPDATE notifications SET isRead = :isRead WHERE id = :id")
    suspend fun updateRead(id: Long, isRead: Boolean)

    // Feature 3: Update tags
    @Query("UPDATE notifications SET tags = :tags WHERE id = :id")
    suspend fun updateTags(id: Long, tags: String?)

    // Feature 2: Get hourly distribution for today
    @Query("SELECT * FROM notifications WHERE timestamp >= :startOfDay ORDER BY timestamp ASC")
    suspend fun getTodayNotifications(startOfDay: Long): List<NotificationEntity>

    // --- Merged from base.apk (com.example.fluter) ---

    // Recent Codes widget: most recent notifications with a detected OTP/verification code
    @Query("SELECT * FROM notifications WHERE isOtp = 1 ORDER BY timestamp DESC LIMIT :limit")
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
        "SELECT * FROM notifications WHERE packageName = :packageName " +
        "AND title IS :title AND content IS :content ORDER BY timestamp DESC LIMIT 1"
    )
    suspend fun findLatestMatch(packageName: String, title: String?, content: String?): NotificationEntity?

    @Query("UPDATE notifications SET recalledAt = :recalledAt WHERE id = :id")
    suspend fun markRecalled(id: Long, recalledAt: Long)

    @Query("SELECT COUNT(*) FROM notifications WHERE recalledAt >= :since")
    suspend fun getRecalledCountSince(since: Long): Int

    // --- New feature B: Code Shredder ---

    // Captured codes that are older than the user's shred window and haven't
    // been wiped yet.
    @Query("SELECT * FROM notifications WHERE isOtp = 1 AND codeShredded = 0 AND timestamp < :cutoff")
    suspend fun getShreddableCodes(cutoff: Long): List<NotificationEntity>

    // Wipes a code in place. The row itself is kept (so the archive still shows
    // "a code arrived from X at Y"), only the digits are destroyed.
    @Query(
        "UPDATE notifications SET extractedCode = NULL, title = :title, content = :content, " +
        "codeShredded = 1 WHERE id = :id"
    )
    suspend fun shredCode(id: Long, title: String?, content: String?)
}

data class AppNotificationCount(
    val packageName: String,
    val count: Int
)
