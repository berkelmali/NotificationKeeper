package com.example.notification_keeper.data

import android.content.Context
import com.example.notification_keeper.data.dao.NotificationDao
import com.example.notification_keeper.data.database.AppDatabase
import com.example.notification_keeper.data.entity.NotificationEntity
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment

@RunWith(RobolectricTestRunner::class)
class ArchiveWatchTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private val dao: NotificationDao get() = AppDatabase.getDatabase(context).notificationDao()

    @After
    fun stop() {
        AppDatabase.forget()
        ArchiveWatch.forget()
    }

    private suspend fun keep(text: String?): Long = dao.insert(
        NotificationEntity(
            packageName = "app", title = "Ayşe", content = text, subText = null, timestamp = 1_000, category = null,
            groupKey = null, isGroupSummary = false, messagingUser = null,
        )
    )

    private suspend fun changes() = ArchiveWatch.changes(context)

    @Test
    fun `nothing is known before the archive was read`() = runBlocking {
        keep("a")
        assertNull(changes())
    }

    @Test
    fun `what came, went and changed is named, each time once`() = runBlocking {
        val (a, b, c) = listOf("a", "b", "c").map { keep(it) }
        ArchiveWatch.start(context)
        assertEquals(emptyList<Long>(), changes())
        dao.deleteById(a)
        dao.setRead(listOf(b), true)
        val d = keep("d")
        assertEquals(listOf(a, b, d), changes())
        assertEquals(emptyList<Long>(), changes())
        dao.deleteAll()
        assertEquals(listOf(b, c, d), changes())
        assertEquals(listOf(keep("e")), changes())
    }

    @Test
    fun `reading a small archive, or the first page of a large one, starts over`() = runBlocking {
        val (a, b, c) = listOf("a", "b", "c").map { keep(it) }
        assertEquals(listOf(c, b), ArchiveWatch.newest(context, 2).map { it.id })
        assertNull("the screen does not wait for it", changes())
        assertEquals(listOf(a, b), ArchiveWatch.page(context, 0, 2).map { it.id })
        val d = keep("d")
        assertEquals(listOf(c, d), ArchiveWatch.page(context, b, 2).map { it.id })
        assertEquals("a later page does not hide what came since the first", listOf(d), changes())
        dao.deleteById(a)
        assertEquals(listOf(d, c, b), ArchiveWatch.newest(context, 4).map { it.id })
        assertEquals(emptyList<Long>(), changes())
    }

    @Test
    fun `everything that can change about a row is noticed`() = runBlocking {
        val id = keep("Kod 123456")
        ArchiveWatch.start(context)
        val edits = listOf<suspend () -> Unit>(
            { dao.updateStarred(id, true) },
            { dao.updateRead(listOf(id), true) },
            { dao.updateTags(id, "iş") },
            { dao.updateTags(id, "ev") },
            { dao.attachImage(id, "/a.jpg") },
            { dao.attachFile(id, "/a.pdf", "application/pdf", "a.pdf") },
            { dao.clearFiles(listOf(id)) },
            { dao.markRecalled(id, 5) },
            { dao.setReminder(id, 9) },
            { dao.setReminder(id, null) },
            { dao.updateEdited(id, "Kod 654321", "Kod 123456", 1_000, true, "654321", false, false) },
            { dao.shredCode(id, "Ayşe", "Kod ••••••", "Kod ••••••") },
        )
        edits.forEachIndexed { i, edit ->
            edit()
            assertEquals("edit $i", listOf(id), changes())
        }
    }
}
