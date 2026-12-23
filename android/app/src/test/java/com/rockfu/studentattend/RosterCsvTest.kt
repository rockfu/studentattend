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

    @Test
    fun classStatisticsGroupByGradeThenClass() {
        val students = listOf(
            Student("S001", "2026001", "陳大文", "Chan Tai Man", "1A", "1000000001"),
            Student("S002", "2026002", "李小明", "Lee Siu Ming", "1A", "1000000002"),
            Student("S007", "TEST001", "測試卡", "Test Card", "測試", "0007679246"),
        )
        val stats = ClassStatistics.build(students, setOf("S001", "S007"))
        assertEquals(listOf("1年級", "其他"), stats.grades.map { it.title })
        assertEquals(1, stats.grades[0].classes[0].present)
        assertEquals(1, stats.grades[0].classes[0].absent)
        assertEquals(2, stats.present)
        assertEquals(1, stats.absent)
    }
}
