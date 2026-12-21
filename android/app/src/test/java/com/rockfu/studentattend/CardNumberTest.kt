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
    fun preservesLeadingZeros() {
        assertEquals("0007679246", CardNumber.normalize("0007679246"))
    }

    @Test
    fun keepsElevenDigitValue() {
        assertEquals("00007679246", CardNumber.normalize("00007679246"))
    }

    @Test
    fun stripsAndPads() {
        assertEquals("0000012345", CardNumber.normalize("  12345\n"))
    }

    @Test
    fun rejectsEmpty() {
        assertNull(CardNumber.normalize("abc"))
    }
}
