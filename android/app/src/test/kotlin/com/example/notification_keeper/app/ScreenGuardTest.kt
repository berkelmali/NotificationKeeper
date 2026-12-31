package com.example.notification_keeper.app

import android.app.Activity
import android.view.WindowManager
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
class ScreenGuardTest {
    private val activity = Robolectric.buildActivity(Activity::class.java).create().get()
    private val secure get() = activity.window.attributes.flags and WindowManager.LayoutParams.FLAG_SECURE != 0

    @Test
    fun `the switch alone decides from Android 13 on`() {
        ScreenGuard.apply(activity, vaultOn = true)
        assertEquals(false, secure)
        ScreenGuard.set(activity, true)
        assertEquals(true, secure)
        ScreenGuard.apply(activity, vaultOn = false)
        assertEquals("the vault has no say in it", true, secure)
        ScreenGuard.set(activity, false)
        assertEquals(false, secure)
    }

    @Test
    @Config(sdk = [31])
    fun `before Android 13 the vault blocks them as well`() {
        ScreenGuard.apply(activity, vaultOn = true)
        assertEquals(true, secure)
        ScreenGuard.apply(activity, vaultOn = false)
        assertEquals(false, secure)
    }
}
