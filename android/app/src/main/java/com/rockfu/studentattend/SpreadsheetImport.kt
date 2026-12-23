package com.rockfu.studentattend

import android.content.Context
import android.net.Uri
import android.util.Xml
import org.xmlpull.v1.XmlPullParser
import java.io.ByteArrayInputStream
import java.util.zip.ZipInputStream

object SpreadsheetImport {
    val rosterMimeTypes = arrayOf(
        "text/csv",
        "text/comma-separated-values",
        "application/csv",
        "application/vnd.ms-excel",
        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
    )

    fun csvText(context: Context, uri: Uri): String {
        val name = uri.lastPathSegment.orEmpty().lowercase()
        val bytes = context.contentResolver.openInputStream(uri)?.use { it.readBytes() }
            ?: error("未能讀取這個檔案")
        if (name.endsWith(".xls") && !name.endsWith(".xlsx")) {
            error("請將 Excel 另存為 .xlsx 或 .csv")
        }
        if (name.endsWith(".xlsx") || looksLikeZip(bytes) && !name.endsWith(".csv")) {
            return csvFromXlsx(bytes)
        }
        return decodeText(bytes)
    }

    fun photoFiles(context: Context, uri: Uri): List<Pair<String, ByteArray>> {
        val bytes = context.contentResolver.openInputStream(uri)?.use { it.readBytes() }
            ?: error("未能讀取這個 ZIP")
        return photoFiles(bytes)
    }

    fun photoFiles(bytes: ByteArray): List<Pair<String, ByteArray>> {
        val imageExtensions = setOf("jpg", "jpeg", "png", "heic", "webp")
        val files = mutableListOf<Pair<String, ByteArray>>()
        ZipInputStream(ByteArrayInputStream(bytes)).use { zip ->
            while (true) {
                val entry = zip.nextEntry ?: break
                if (entry.isDirectory) continue
                val fileName = entry.name.substringAfterLast('/')
                val ext = fileName.substringAfterLast('.', "").lowercase()
                if (fileName.startsWith(".") || ext !in imageExtensions) continue
                files += fileName to zip.readBytes()
            }
        }
        return files
    }

    fun csvFromXlsx(bytes: ByteArray): String {
        var sharedXml: ByteArray? = null
        var sheetXml: ByteArray? = null
        ZipInputStream(ByteArrayInputStream(bytes)).use { zip ->
            while (true) {
                val entry = zip.nextEntry ?: break
                val name = entry.name.lowercase()
                when {
                    name.endsWith("sharedstrings.xml") -> sharedXml = zip.readBytes()
                    sheetXml == null && name.contains("xl/worksheets/sheet") && name.endsWith(".xml") -> {
                        sheetXml = zip.readBytes()
                    }
                }
            }
        }
        val sheet = sheetXml ?: error("檔案沒有學生資料")
        val strings = sharedXml?.let(::parseSharedStrings) ?: emptyList()
        val rows = parseSheet(sheet, strings)
        if (rows.isEmpty()) error("檔案沒有學生資料")
        return rows.joinToString("\n") { row -> row.joinToString(",") { escape(it) } } + "\n"
    }

    private fun parseSharedStrings(data: ByteArray): List<String> {
        val parser = Xml.newPullParser()
        parser.setInput(ByteArrayInputStream(data), "UTF-8")
        val strings = mutableListOf<String>()
        var current = StringBuilder()
        var inItem = false
        var inText = false
        var event = parser.eventType
        while (event != XmlPullParser.END_DOCUMENT) {
            when (event) {
                XmlPullParser.START_TAG -> {
                    if (parser.name == "si") {
                        inItem = true
                        current = StringBuilder()
                    } else if (parser.name == "t") {
                        inText = true
                    }
                }
                XmlPullParser.TEXT -> if (inText) current.append(parser.text)
                XmlPullParser.END_TAG -> {
                    if (parser.name == "t") inText = false
                    if (parser.name == "si" && inItem) {
                        strings += current.toString()
                        inItem = false
                    }
                }
            }
            event = parser.next()
        }
        return strings
    }

    private fun parseSheet(data: ByteArray, sharedStrings: List<String>): List<List<String>> {
        val parser = Xml.newPullParser()
        parser.setInput(ByteArrayInputStream(data), "UTF-8")
        val rows = mutableListOf<List<String>>()
        var currentRow = mutableMapOf<Int, String>()
        var currentColumn = 0
        var currentType = ""
        var currentValue = StringBuilder()
        var inValue = false
        var maxColumn = 0
        var event = parser.eventType
        while (event != XmlPullParser.END_DOCUMENT) {
            when (event) {
                XmlPullParser.START_TAG -> when (parser.name) {
                    "row" -> currentRow = mutableMapOf()
                    "c" -> {
                        currentType = parser.getAttributeValue(null, "t").orEmpty()
                        currentValue = StringBuilder()
                        currentColumn = columnIndex(parser.getAttributeValue(null, "r").orEmpty())
                        maxColumn = maxOf(maxColumn, currentColumn)
                    }
                    "v", "t" -> inValue = true
                }
                XmlPullParser.TEXT -> if (inValue) currentValue.append(parser.text)
                XmlPullParser.END_TAG -> when (parser.name) {
                    "v", "t" -> inValue = false
                    "c" -> currentRow[currentColumn] = resolvedValue(currentType, currentValue.toString(), sharedStrings)
                    "row" -> {
                        val width = maxOf(maxColumn + 1, (currentRow.keys.maxOrNull() ?: -1) + 1)
                        val values = (0 until width).map { currentRow[it].orEmpty() }
                        if (values.any { it.isNotBlank() }) rows += values
                    }
                }
            }
            event = parser.next()
        }
        return rows
    }

    private fun resolvedValue(type: String, rawValue: String, sharedStrings: List<String>): String {
        val raw = rawValue.trim()
        if (type == "s") {
            val index = raw.toIntOrNull()
            if (index != null && index in sharedStrings.indices) return sharedStrings[index]
        }
        if (type == "inlineStr" || type == "str") return raw
        val number = raw.toDoubleOrNull()
        if (number != null && number % 1.0 == 0.0 && kotlin.math.abs(number) < 1_000_000_000_000) {
            return number.toLong().toString()
        }
        return raw
    }

    private fun columnIndex(cellRef: String): Int {
        val letters = cellRef.takeWhile { it.isLetter() }
        var index = 0
        for (character in letters.uppercase()) {
            index = index * 26 + (character - 'A' + 1)
        }
        return (index - 1).coerceAtLeast(0)
    }

    private fun looksLikeZip(bytes: ByteArray): Boolean {
        return bytes.size >= 2 && bytes[0] == 0x50.toByte() && bytes[1] == 0x4b.toByte()
    }

    private fun decodeText(bytes: ByteArray): String {
        if (bytes.size >= 3 && bytes[0] == 0xEF.toByte() && bytes[1] == 0xBB.toByte() && bytes[2] == 0xBF.toByte()) {
            return String(bytes, 3, bytes.size - 3, Charsets.UTF_8)
        }
        return String(bytes, Charsets.UTF_8)
    }

    private fun escape(value: String): String {
        return if (value.contains(",") || value.contains("\"") || value.contains("\n")) {
            "\"${value.replace("\"", "\"\"")}\""
        } else {
            value
        }
    }
}

data class ClassAttendanceStat(
    val className: String,
    val present: Int,
    val absent: Int,
    val total: Int,
)

data class GradeAttendanceStat(
    val title: String,
    val classes: List<ClassAttendanceStat>,
)

data class SchoolAttendanceStat(
    val grades: List<GradeAttendanceStat>,
    val present: Int,
    val absent: Int,
    val total: Int,
)

object ClassStatistics {
    fun build(students: List<Student>, arrivedIds: Set<String>): SchoolAttendanceStat {
        val grouped = students.groupBy { it.className }
        val grades = mutableMapOf<Int, MutableList<ClassAttendanceStat>>()
        val other = mutableListOf<ClassAttendanceStat>()
        grouped.keys.sorted().forEach { className ->
            val members = grouped[className].orEmpty()
            val present = members.count { it.id in arrivedIds }
            val stat = ClassAttendanceStat(className, present, members.size - present, members.size)
            val grade = gradeNumber(className)
            if (grade != null) {
                grades.getOrPut(grade) { mutableListOf() }.add(stat)
            } else {
                other += stat
            }
        }
        val result = grades.keys.sorted().map { grade ->
            GradeAttendanceStat("${grade}年級", grades[grade].orEmpty().sortedBy { it.className })
        }.toMutableList()
        if (other.isNotEmpty()) {
            result += GradeAttendanceStat("其他", other.sortedBy { it.className })
        }
        val present = students.count { it.id in arrivedIds }
        return SchoolAttendanceStat(result, present, students.size - present, students.size)
    }

    fun gradeNumber(className: String): Int? {
        val digits = className.takeWhile { it.isDigit() }
        return digits.toIntOrNull()
    }
}
