package com.example.notification_keeper.service

import com.example.notification_keeper.service.InstantAlertPlan.Body
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class InstantAlertPlanTest {

    @Test
    fun `a captured code is shown and can be copied`() {
        val plan = InstantAlertPlan.capture(isOtp = true, title = "Garanti BBVA", code = "482913", vaultOn = false)
        assertEquals(Body.Code("482913"), plan.body)
        assertEquals("482913", plan.copyCode)
    }

    @Test
    fun `with the vault on the alert shows no code and has no copy button`() {
        val plan = InstantAlertPlan.capture(isOtp = true, title = "Garanti BBVA", code = "482913", vaultOn = true)
        assertEquals(Body.Locked, plan.body)
        assertNull(plan.copyCode)
    }

    @Test
    fun `a keyword match shows its title, or nothing while the vault is on`() {
        assertEquals(Body.Text("Kargo: teslim edildi"), InstantAlertPlan.capture(false, "Kargo: teslim edildi", null, false).body)
        assertNull(InstantAlertPlan.capture(false, "Kargo: teslim edildi", null, false).copyCode)
        assertEquals(Body.Locked, InstantAlertPlan.capture(false, "Kargo: teslim edildi", null, true).body)
    }

    @Test
    fun `a code alert without a code falls back to the title, then to the generic text`() {
        assertEquals(Body.Text("Banka"), InstantAlertPlan.capture(true, "Banka", "  ", false).body)
        assertEquals(Body.Fallback, InstantAlertPlan.capture(true, null, null, false).body)
        assertNull(InstantAlertPlan.capture(true, null, null, false).copyCode)
    }

    @Test
    fun `a deleted-message alert names the sender, unless the vault is on`() {
        assertEquals(Body.Text("Ayşe"), InstantAlertPlan.recall("Ayşe", vaultOn = false))
        assertEquals(Body.Fallback, InstantAlertPlan.recall("Ayşe", vaultOn = true))
        assertEquals(Body.Fallback, InstantAlertPlan.recall(" ", vaultOn = false))
    }
}
