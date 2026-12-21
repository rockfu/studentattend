package com.rockfu.studentattend

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class RosterCsvTest {
    @Test
    fun previewKeepsLeadingZerosAndReportsErrors() {
        val existing = listOf(
            Student("S007", "TEST001", "測試卡", "Test Card", "測試", "0007679246")
        )
        val csv = """
            學號,中文姓名,英文姓名,班別,卡號
            S100,陳小明,Chan Siu Ming,1A,0007679246
            ,缺名字,Missing,1A,1000000099
        """.trimIndent()
        val preview = RosterCSV.parse(csv, existing, CsvImportMode.UPSERT)
        assertEquals("0007679246", preview.rows[0].normalizedCard)
        assertTrue(preview.rows[0].errors.any { it.contains("卡號已屬於") })
        assertTrue(preview.rows[1].errors.contains("缺少學號"))
    }

    @Test
    fun rosterExportKeepsCard() {
        val csv = RosterCSV.rosterCsv(
            listOf(Student("S007", "TEST001", "測試卡", "Test Card", "測試", "0007679246"))
        )
        assertTrue(csv.contains("0007679246"))
    }
}
