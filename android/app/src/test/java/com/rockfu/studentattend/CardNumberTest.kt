package com.rockfu.studentattend

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class CardNumberTest {
    @Test
    fun keepsTenDigits() {
        assertEquals("1000000001", CardNumber.normalize("1000000001"))
    }

    @Test
    fun stripsAndPads() {
        assertEquals("0000012345", CardNumber.normalize("  12345\n"))
    }

    @Test
    fun keepsLastTenDigits() {
        assertEquals("1000000001", CardNumber.normalize("991000000001"))
    }

    @Test
    fun rejectsEmpty() {
        assertNull(CardNumber.normalize("abc"))
    }
}
