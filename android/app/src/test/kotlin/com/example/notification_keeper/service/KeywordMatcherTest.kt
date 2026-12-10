package com.example.notification_keeper.service

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class KeywordMatcherTest {
    private fun matches(text: String?, vararg keywords: String) = KeywordMatcher.matches(text, keywords.toList())

    @Test
    fun `Turkish capitals match the keyword as written`() {
        assertTrue(matches("İADE talebiniz onaylandı", "iade"))
        assertTrue(matches("IŞIK faturanız hazır", "ışık"))
        assertTrue(matches("ÖDEME alındı", "ödeme"))
        assertTrue(matches("Çağrı merkezi aradı", "ÇAĞRI"))
    }

    @Test
    fun `a message without Turkish letters still matches`() {
        assertTrue(matches("Tek kullanimlik sifreniz: 482910", "şifreniz"))
        assertTrue(matches("Odeme hatirlatmasi", "ödeme"))
    }

    @Test
    fun `English stays English`() {
        assertTrue(matches("Your INVOICE is ready", "invoice"))
        assertTrue(matches("Server is DOWN!", "down"))
    }

    @Test
    fun `only whole words count`() {
        assertFalse(matches("Kiadeli ürün", "iade"))
        assertFalse(matches("iadesi yapıldı", "iade"))
        assertTrue(matches("Acil: iade, kargo", "iade"))
        assertTrue(matches("(iade)", "iade"))
    }

    @Test
    fun `a keyword of several words or with symbols is found as written`() {
        assertTrue(matches("Kartınızın SON ÖDEME tarihi yarın", "son ödeme"))
        assertTrue(matches("bugün #acil toplantı", "#acil"))
    }

    @Test
    fun `nothing to look for, or nowhere to look, is no match`() {
        assertFalse(matches("İade", *emptyArray<String>()))
        assertFalse(matches(null, "iade"))
        assertFalse(matches("İade", "   "))
    }
}
