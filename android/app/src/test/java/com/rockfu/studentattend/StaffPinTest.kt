package com.rockfu.studentattend

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class StaffPinTest {
    @Test
    fun defaultPinIsDocumentedSample() {
        assertEquals("1234", StaffSettingsStore.DEFAULT_PIN)
    }

    @Test
    fun realCardKeepsLeadingZeros() {
        assertEquals("0007679246", CardNumber.normalize("0007679246"))
        assertFalse(CardNumber.normalize("00007679246") == "0007679246")
        assertTrue(CardNumber.normalize("1000000002") == "1000000002")
    }
}
