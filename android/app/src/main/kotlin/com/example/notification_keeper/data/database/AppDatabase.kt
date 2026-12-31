package com.example.notification_keeper.data.database

import android.content.Context
import android.util.Log
import androidx.room.Database
import androidx.room.Room
import androidx.room.RoomDatabase
import androidx.room.migration.Migration
import androidx.sqlite.db.SupportSQLiteDatabase
import com.example.notification_keeper.data.dao.AppPreferenceDao
import com.example.notification_keeper.data.dao.BridgeDao
import com.example.notification_keeper.data.dao.NotificationDao
import com.example.notification_keeper.data.entity.AppPreferenceEntity
import com.example.notification_keeper.data.entity.NotificationEntity
import com.example.notification_keeper.data.entity.OutgoingEvent
import com.example.notification_keeper.data.entity.SeenEvent

@Database(
    entities = [NotificationEntity::class, AppPreferenceEntity::class, OutgoingEvent::class, SeenEvent::class],
    version = 12,
    exportSchema = false,
)
abstract class AppDatabase : RoomDatabase() {
    abstract fun notificationDao(): NotificationDao
    abstract fun appPreferenceDao(): AppPreferenceDao
    abstract fun bridgeDao(): BridgeDao

    companion object {
        @Volatile
        private var INSTANCE: AppDatabase? = null

        private val MIGRATION_1_2 = object : Migration(1, 2) {
            override fun migrate(db: SupportSQLiteDatabase) {
                db.execSQL("ALTER TABLE notifications ADD COLUMN isRead INTEGER NOT NULL DEFAULT 0")
                db.execSQL("ALTER TABLE notifications ADD COLUMN isStarred INTEGER NOT NULL DEFAULT 0")
            }
        }

        private val MIGRATION_2_3 = object : Migration(2, 3) {
            override fun migrate(db: SupportSQLiteDatabase) {
                // Feature 3: Add tags column for notification tagging
                db.execSQL("ALTER TABLE notifications ADD COLUMN tags TEXT DEFAULT NULL")
            }
        }

        // Merged from base.apk (com.example.fluter): OTP detection + Keyword Radar columns
        private val MIGRATION_3_4 = object : Migration(3, 4) {
            override fun migrate(db: SupportSQLiteDatabase) {
                db.execSQL("ALTER TABLE notifications ADD COLUMN isOtp INTEGER NOT NULL DEFAULT 0")
                db.execSQL("ALTER TABLE notifications ADD COLUMN extractedCode TEXT DEFAULT NULL")
                db.execSQL("ALTER TABLE notifications ADD COLUMN isPriorityFlagged INTEGER NOT NULL DEFAULT 0")

                db.execSQL("CREATE INDEX IF NOT EXISTS idx_notifications_otp ON notifications(timestamp DESC) WHERE isOtp = 1")
                db.execSQL("CREATE INDEX IF NOT EXISTS idx_notifications_priority ON notifications(timestamp DESC) WHERE isPriorityFlagged = 1")
            }
        }

        // New feature: per-app temporary snooze
        private val MIGRATION_4_5 = object : Migration(4, 5) {
            override fun migrate(db: SupportSQLiteDatabase) {
                db.execSQL("ALTER TABLE app_preferences ADD COLUMN snoozedUntil INTEGER DEFAULT NULL")
            }
        }

        // New feature: image attachment preview
        private val MIGRATION_5_6 = object : Migration(5, 6) {
            override fun migrate(db: SupportSQLiteDatabase) {
                db.execSQL("ALTER TABLE notifications ADD COLUMN imagePath TEXT DEFAULT NULL")
            }
        }

        // New features: Recall Radar (recalledAt) + Code Shredder (codeShredded)
        private val MIGRATION_6_7 = object : Migration(6, 7) {
            override fun migrate(db: SupportSQLiteDatabase) {
                db.execSQL("ALTER TABLE notifications ADD COLUMN recalledAt INTEGER DEFAULT NULL")
                db.execSQL("ALTER TABLE notifications ADD COLUMN codeShredded INTEGER NOT NULL DEFAULT 0")

                // BUG FIX: MIGRATION_3_4 created two partial indexes that are not
                // declared on NotificationEntity. Room validates the *final* schema
                // once, after the whole migration chain has run, and an index it did
                // not expect makes that check fail with
                //   "Migration didn't properly handle: notifications(...)"
                // - i.e. every user upgrading from a v3-or-later database crashed on
                // launch, while fresh installs (built straight from the entity) were
                // fine. Partial indexes can't be expressed with @Index, so the fix is
                // to drop them; because Room validates only after the last migration,
                // dropping them here repairs the chain for v3, v4, v5 and v6 users
                // alike. The queries they backed are simple ORDER BY/WHERE scans over
                // a table that stays small thanks to the retention worker.
                db.execSQL("DROP INDEX IF EXISTS idx_notifications_otp")
                db.execSQL("DROP INDEX IF EXISTS idx_notifications_priority")
            }
        }

        // An edited message keeps what it said before, an answer from the
        // notification is known as one, and the archive is read by time.
        private val MIGRATION_7_8 = object : Migration(7, 8) {
            override fun migrate(db: SupportSQLiteDatabase) {
                db.execSQL("ALTER TABLE notifications ADD COLUMN isOwn INTEGER NOT NULL DEFAULT 0")
                db.execSQL("ALTER TABLE notifications ADD COLUMN earlierText TEXT DEFAULT NULL")
                db.execSQL("CREATE INDEX IF NOT EXISTS index_notifications_timestamp ON notifications (timestamp)")
                db.execSQL(
                    "CREATE INDEX IF NOT EXISTS index_notifications_packageName_timestamp " +
                        "ON notifications (packageName, timestamp)"
                )
                db.execSQL("ALTER TABLE app_preferences ADD COLUMN snoozedFrom INTEGER DEFAULT NULL")
                restoreShreddedNames(db)
            }
        }

        // Videos, voice messages and documents, and reminders.
        private val MIGRATION_8_9 = object : Migration(8, 9) {
            override fun migrate(db: SupportSQLiteDatabase) {
                db.execSQL("ALTER TABLE notifications ADD COLUMN attachmentPath TEXT DEFAULT NULL")
                db.execSQL("ALTER TABLE notifications ADD COLUMN attachmentType TEXT DEFAULT NULL")
                db.execSQL("ALTER TABLE notifications ADD COLUMN attachmentName TEXT DEFAULT NULL")
                db.execSQL("ALTER TABLE notifications ADD COLUMN remindAt INTEGER DEFAULT NULL")
            }
        }

        // What waits for the daily digest.
        private val MIGRATION_9_10 = object : Migration(9, 10) {
            override fun migrate(db: SupportSQLiteDatabase) {
                db.execSQL("ALTER TABLE notifications ADD COLUMN digestAt INTEGER DEFAULT NULL")
            }
        }

        // The Device Bridge: what a paired phone sent, and what is to go to it.
        private val MIGRATION_10_11 = object : Migration(10, 11) {
            override fun migrate(db: SupportSQLiteDatabase) {
                db.execSQL("ALTER TABLE notifications ADD COLUMN sourceDevice TEXT DEFAULT NULL")
                db.execSQL("CREATE TABLE IF NOT EXISTS bridge_outbox (id TEXT NOT NULL, body TEXT NOT NULL, createdAt INTEGER NOT NULL, PRIMARY KEY(id))")
                db.execSQL("CREATE TABLE IF NOT EXISTS bridge_seen (id TEXT NOT NULL, at INTEGER NOT NULL, PRIMARY KEY(id))")
            }
        }

        // What the user chose for one app alone.
        private val MIGRATION_11_12 = object : Migration(11, 12) {
            override fun migrate(db: SupportSQLiteDatabase) {
                db.execSQL("ALTER TABLE app_preferences ADD COLUMN titleOnly INTEGER NOT NULL DEFAULT 0")
                db.execSQL("ALTER TABLE app_preferences ADD COLUMN retentionDays INTEGER DEFAULT NULL")
            }
        }

        /**
         * Up to 2.0.5 the Code Shredder took the digits out of the chat's name
         * too, so the codes of every short number ended up in one chat called
         * "••••". The sender's name was left alone: where it fits the bullets,
         * it is the name that was there.
         */
        private fun restoreShreddedNames(db: SupportSQLiteDatabase) {
            val names = mutableMapOf<Long, String>()
            db.query(
                "SELECT id, title, messagingUser FROM notifications " +
                    "WHERE codeShredded = 1 AND title LIKE '%•%' AND messagingUser IS NOT NULL"
            ).use { rows ->
                while (rows.moveToNext()) {
                    val title = rows.getString(1)
                    val sender = rows.getString(2)
                    val fits = title.length == sender.length &&
                        title.zip(sender).all { (left, was) -> left == was || left == '•' && was.isDigit() }
                    if (fits) names[rows.getLong(0)] = sender
                }
            }
            for ((id, name) in names) {
                db.execSQL("UPDATE notifications SET title = ? WHERE id = ?", arrayOf<Any>(name, id))
            }
        }

        fun getDatabase(context: Context): AppDatabase =
            INSTANCE ?: synchronized(this) {
                INSTANCE ?: build(context).also { INSTANCE = it }
            }

        /**
         * Empties the log SQLite writes every change to first, "-wal". What was
         * deleted or destroyed is overwritten in the database itself, but this
         * file still had it, until so much else happened that SQLite emptied it.
         *
         * False when somebody was reading: CodeShredWorker tries again. Not for
         * the main thread.
         */
        fun emptyLog(context: Context): Boolean = try {
            getDatabase(context).openHelper.writableDatabase.query("PRAGMA wal_checkpoint(TRUNCATE)")
                .use { it.moveToFirst() && it.getInt(0) == 0 }
        } catch (e: Exception) {
            Log.w("AppDatabase", "The log is not emptied yet: ${e.message}")
            false
        }

        /** For tests, each of which starts with a phone of its own. */
        internal fun forget() {
            INSTANCE?.close()
            INSTANCE = null
        }

        internal fun build(context: Context): AppDatabase =
            Room.databaseBuilder(context.applicationContext, AppDatabase::class.java, "notification_keeper_database")
                .addMigrations(
                    MIGRATION_1_2, MIGRATION_2_3, MIGRATION_3_4, MIGRATION_4_5, MIGRATION_5_6, MIGRATION_6_7,
                    MIGRATION_7_8, MIGRATION_8_9, MIGRATION_9_10, MIGRATION_10_11, MIGRATION_11_12,
                )
                // Every upgrade path has a migration above. A missing one must
                // fail loudly in testing, not wipe someone's archive: only a
                // downgrade (an older build over a newer database) starts over.
                .fallbackToDestructiveMigrationOnDowngrade()
                .build()
    }
}
