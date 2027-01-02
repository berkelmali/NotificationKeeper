package com.example.notification_keeper.service

import android.content.Context
import android.provider.Settings
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.shadows.ShadowActivityManager

/** For how much of the week Android delivered, from the little an app gets to know of that. */
@RunWith(RobolectricTestRunner::class)
class ListenerHealthTest {
    private val context: Context = RuntimeEnvironment.getApplication()

    @Before
    @After
    fun forget() = ListenerHealth.forget()

    private fun started(connected: Boolean = true) = ListenerHealth(since = T0, seen = T0, boot = 1, down = if (connected) null else T0)
    private fun ListenerHealth.share(now: Long) = Math.round(week(now).upFor * 1000) / 10.0

    @Test
    fun `while the app runs, nothing was interrupted, however long nobody looked`() {
        val log = started()
        log.look(T0 + 30 * HOUR, 1, delivers = true)
        val week = log.week(T0 + 30 * HOUR)
        assertEquals(1.0, week.upFor, 0.0)
        assertEquals(emptyList<LongRange>(), week.gaps)
        assertEquals("it has not been a week", T0, week.from)
    }

    @Test
    fun `a dropped listener is an interruption until it is back`() {
        val log = started()
        log.look(T0 + 90 * HOUR, 1, delivers = false)
        assertFalse(log.connected)
        // Since it was last seen at work, as nothing says when it was dropped.
        assertEquals(0.0, log.share(T0 + 100 * HOUR), 0.0)
        log.look(T0 + 100 * HOUR, 1, delivers = true)
        assertTrue(log.connected)
        assertEquals(1, log.week(T0 + 100 * HOUR).gaps.size)
    }

    @Test
    fun `being told of the drop at once, only what came after counts`() {
        val log = started()
        log.look(T0 + 90 * HOUR, 1, delivers = true)
        log.look(T0 + 90 * HOUR, 1, delivers = false)
        log.look(T0 + 95 * HOUR, 1, delivers = false)
        log.look(T0 + 100 * HOUR, 1, delivers = true)
        assertEquals(listOf(T0 + 90 * HOUR..T0 + 100 * HOUR), log.week(T0 + 100 * HOUR).gaps)
        assertEquals(90.0, log.share(T0 + 100 * HOUR), 0.0)
    }

    @Test
    fun `stopped and back at once is no interruption, stopped for hours is one`() {
        val log = started()
        log.look(T0 + 10 * HOUR, 1, delivers = true, stopped = T0 + 10 * HOUR - 20_000)
        assertEquals(0, log.week(T0 + 10 * HOUR).gaps.size)
        log.look(T0 + 20 * HOUR, 1, delivers = true, stopped = T0 + 15 * HOUR)
        assertEquals(listOf(T0 + 15 * HOUR..T0 + 20 * HOUR), log.week(T0 + 20 * HOUR).gaps)
        assertEquals(75.0, log.share(T0 + 20 * HOUR), 0.0)
    }

    @Test
    fun `while the phone was off counts neither way, what was down before does`() {
        val log = started()
        log.look(T0 + 10 * HOUR, 2, delivers = true, stopped = T0)
        assertEquals(100.0, log.share(T0 + 10 * HOUR), 0.0)
        log.look(T0 + 10 * HOUR, 2, delivers = false)
        log.look(T0 + 12 * HOUR, 2, delivers = false)
        // Two hours down, off for the night, and there again.
        log.look(T0 + 20 * HOUR, 3, delivers = true)
        assertEquals(listOf(T0 + 10 * HOUR..T0 + 12 * HOUR), log.week(T0 + 20 * HOUR).gaps)
        assertEquals(50.0, log.share(T0 + 22 * HOUR), 0.0)
    }

    @Test
    fun `only the last week counts`() {
        val log = started()
        log.look(T0 + 10 * HOUR, 1, delivers = true, stopped = T0)
        val later = T0 + 10 * HOUR + ListenerHealth.WEEK
        log.look(later - 5 * HOUR, 1, delivers = true)
        assertEquals("half of it is out of sight", 5.0 / (7 * 24), 1 - log.week(later - 5 * HOUR).upFor, 1e-9)
        log.look(later + 1, 1, delivers = true)
        assertEquals(1.0, log.week(later + 1).upFor, 0.0)
    }

    @Test
    fun `a clock that is put back does no harm`() {
        val log = started()
        log.look(T0 + 10 * HOUR, 1, delivers = false)
        log.look(T0 - 50 * HOUR, 1, delivers = true)
        assertTrue(log.week(T0 - 50 * HOUR).upFor in 0.0..1.0)
        assertTrue(log.week(T0 + HOUR).upFor in 0.0..1.0)
    }

    @Test
    fun `it is the same after it was written down`() {
        val log = started()
        log.look(T0 + 10 * HOUR, 1, delivers = true, stopped = T0 + 8 * HOUR)
        log.look(T0 + 12 * HOUR, 2, delivers = false)
        val now = T0 + 15 * HOUR
        val read = ListenerHealth.fromJson(log.toJson())!!
        assertEquals(log.week(now).gaps, read.week(now).gaps)
        assertEquals(log.week(now).upFor, read.week(now).upFor, 0.0)
        assertEquals(log.toJson(), read.toJson())
        assertEquals(null, ListenerHealth.fromJson("nonsense"))
    }

    @Test
    fun `after a start, the phone is asked when the app was stopped`() {
        Settings.Global.putInt(context.contentResolver, Settings.Global.BOOT_COUNT, 4)
        ListenerHealth.note(context, delivers = true, now = T0)
        ListenerHealth.forget()
        val stopped = { at: Long, name: String ->
            shadowOf(context.getSystemService(android.app.ActivityManager::class.java)).addApplicationExitInfo(
                ShadowActivityManager.ApplicationExitInfoBuilder.newBuilder().setProcessName(name).setTimestamp(at).build()
            )
        }
        stopped(T0 - HOUR, context.packageName)
        stopped(T0 + HOUR, "another")
        stopped(T0 + 3 * HOUR, context.packageName)
        stopped(T0 + 5 * HOUR, context.packageName)
        val week = ListenerHealth.week(context, delivers = true, now = T0 + 6 * HOUR)
        assertEquals(listOf(T0 + 3 * HOUR..T0 + 6 * HOUR), week.gaps)
        assertEquals(0.5, week.upFor, 0.0)
    }

    private companion object {
        const val T0 = 1_800_000_000_000L
        const val HOUR = 3_600_000L
    }
}
