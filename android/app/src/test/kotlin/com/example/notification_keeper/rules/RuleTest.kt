package com.example.notification_keeper.rules

import com.example.notification_keeper.rules.Rule.Action
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import java.util.Calendar

@RunWith(RobolectricTestRunner::class)
class RuleTest {
    private fun rule(action: Action, apps: Set<String> = emptySet(), words: List<String> = emptyList(),
        from: Int? = null, to: Int? = null, tag: String? = null, on: Boolean = true) =
        Rule("r", "", on, apps, words, from, to, action, tag)

    @Test
    fun `a word stands for its forms, in either spelling`() {
        val cargo = rule(Action.TAG, words = listOf("kargo", "dağıtım"))
        for (text in listOf("KARGONUZ yolda", "Siparişin kargoya verildi", "Dagitima çıktı", "kargo")) {
            assertTrue(text, cargo.matches("a", text, 0))
        }
        for (text in listOf("Selam", "Autokargo", "")) assertFalse(text, cargo.matches("a", text, 0))
    }

    @Test
    fun `everything a rule names has to fit`() {
        val night = rule(Action.SWEEP, apps = setOf("shop"), words = listOf("indirim"), from = 23 * 60, to = 7 * 60)
        assertTrue(night.matches("shop", "%50 İNDİRİM", 23 * 60))
        assertTrue(night.matches("shop", "indirimler", 6 * 60 + 59))
        assertFalse("it is seven", night.matches("shop", "indirim", 7 * 60))
        assertFalse(night.matches("bank", "indirim", 0))
        assertFalse(night.matches("shop", "siparişin", 0))
        assertFalse(rule(Action.DISCARD, on = false, words = listOf("a")).matches("a", "a", 0))
        assertFalse("nothing named is not everything", rule(Action.DISCARD).matches("a", "a", 0))
    }

    @Test
    fun `what matters is not put out of sight by another rule`() {
        val rules = listOf(
            rule(Action.DISCARD, apps = setOf("shop"), tag = "reklam"), rule(Action.ALERT, words = listOf("teslim"), tag = "kargo"),
        )
        assertTrue(Verdict.of(rules, "shop", "Büyük indirim", 0).discard)
        val delivery = Verdict.of(rules, "shop", "Bugün teslim ediliyor", 0)
        assertFalse(delivery.discard)
        assertFalse(delivery.sweep)
        assertTrue(delivery.alert)
        assertEquals("reklam,kargo", delivery.tags)
        val digest = Verdict.of(listOf(rule(Action.DIGEST, apps = setOf("shop"))), "shop", "x", 0)
        assertTrue(digest.digest && digest.sweep)
    }

    @Test
    fun `rules come back as the app wrote them`() {
        val rules = Rule.decode(
            """[{"id":"1","name":"Kargo","on":true,"apps":[],"words":["kargo"," "],"from":null,"to":null,"action":"star","tag":"kargo"},
               {"id":"2","name":"Gece","on":false,"apps":["a"],"words":[],"from":1380,"to":420,"action":"digest","tag":null},
               {"id":"3","name":"","action":"fromTheFuture"}]"""
        )
        assertEquals(listOf(Action.STAR, Action.DIGEST), rules.map { it.action })
        assertEquals(listOf("kargo"), rules[0].words)
        assertEquals(1380, rules[1].from)
        assertNull(rules[1].tag)
        assertTrue(Rule.decode("not json").isEmpty() && Rule.decode(null).isEmpty())
    }

    @Test
    fun `the next digest is later today, or tomorrow morning`() {
        fun at(day: Int, hour: Int, minute: Int = 0) =
            Calendar.getInstance().apply { clear(); set(2026, Calendar.DECEMBER, day, hour, minute) }.timeInMillis
        val times = listOf(20 * 60, 13 * 60)
        assertEquals(at(23, 13), Planner.nextTime(times, at(23, 9)))
        assertEquals(at(23, 20), Planner.nextTime(times, at(23, 13)))
        assertEquals(at(24, 13), Planner.nextTime(times, at(23, 21, 30)))
        assertNull(Planner.nextTime(emptyList(), at(23, 9)))
    }
}
