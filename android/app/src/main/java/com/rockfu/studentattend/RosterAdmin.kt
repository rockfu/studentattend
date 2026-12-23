package com.rockfu.studentattend

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID

class RosterStore(private val file: File, seed: SampleRoster) {
    var roster: SampleRoster = if (file.exists()) read(file) ?: seed else seed

    init {
        persist()
    }

    fun replace(next: SampleRoster) {
        roster = next
        persist()
    }

    fun backup() {
        if (file.exists()) {
            file.copyTo(File(file.parentFile, "roster-backup.json"), overwrite = true)
        }
    }

    private fun persist() {
        val students = JSONArray()
        roster.students.forEach { student ->
            students.put(
                JSONObject()
                    .put("id", student.id)
                    .put("studentNumber", student.studentNumber)
                    .put("chineseName", student.chineseName)
                    .put("englishName", student.englishName)
                    .put("className", student.className)
                    .put("cardNumber", student.cardNumber)
                    .put("photoFileName", student.photoFileName ?: "")
            )
        }
        file.writeText(JSONObject().put("schoolName", roster.schoolName).put("students", students).toString())
    }

    companion object {
        fun from(context: Context, seed: SampleRoster): RosterStore {
            return RosterStore(File(context.filesDir, "roster.json"), seed)
        }

        fun read(file: File): SampleRoster? {
            return try {
                SampleRosterLoader.parse(file.readText())
            } catch (_: Exception) {
                null
            }
        }
    }
}

enum class CsvImportMode(val title: String) {
    REPLACE("全校替換"),
    UPSERT("新增／更新"),
    CARDS_ONLY("只更新卡號"),
}

data class CsvPreviewRow(
    val lineNumber: Int,
    val studentNumber: String,
    val chineseName: String,
    val englishName: String,
    val className: String,
    val rawCard: String,
    val normalizedCard: String?,
    val errors: List<String>,
) {
    val isValid: Boolean get() = errors.isEmpty()
}

data class CsvPreview(val rows: List<CsvPreviewRow>) {
    val validRows: List<CsvPreviewRow> get() = rows.filter { it.isValid }
    val errorRows: List<CsvPreviewRow> get() = rows.filter { !it.isValid }
}

object RosterCSV {
    fun parse(text: String, existing: List<Student>, mode: CsvImportMode): CsvPreview {
        val lines = text.replace("\uFEFF", "").lines().filter { it.isNotBlank() }
        if (lines.isEmpty()) {
            return CsvPreview(listOf(emptyError(1, "CSV 是空的")))
        }
        val headers = split(lines.first()).map { it.trim().lowercase() }
        val index = columnIndex(headers)
        val seenCards = mutableMapOf<String, Int>()
        val seenNumbers = mutableMapOf<String, Int>()
        val rows = mutableListOf<CsvPreviewRow>()
        lines.drop(1).forEachIndexed { offset, line ->
            val lineNumber = offset + 2
            val cols = split(line)
            fun value(key: String): String {
                val i = index[key] ?: return ""
                return if (i < cols.size) cols[i].trim() else ""
            }
            val studentNumber = value("studentNumber")
            val chineseName = value("chineseName")
            val englishName = value("englishName")
            val className = value("className")
            val rawCard = value("cardNumber")
            val errors = mutableListOf<String>()
            if (mode != CsvImportMode.CARDS_ONLY) {
                if (chineseName.isEmpty()) errors += "缺少中文姓名"
                if (className.isEmpty()) errors += "缺少班別"
                if (studentNumber.isEmpty()) errors += "缺少學號"
            } else if (studentNumber.isEmpty()) {
                errors += "缺少學號"
            }
            if (rawCard.isEmpty()) errors += "缺少卡號"
            val normalized = CardNumber.normalize(rawCard)
            if (rawCard.isNotEmpty() && normalized == null) errors += "卡號格式不對"
            if (normalized != null) {
                val first = seenCards[normalized]
                if (first != null) errors += "CSV 內重複卡號（第 $first 行）" else seenCards[normalized] = lineNumber
            }
            if (studentNumber.isNotEmpty()) {
                val first = seenNumbers[studentNumber]
                if (first != null) errors += "CSV 內重複學號（第 $first 行）" else seenNumbers[studentNumber] = lineNumber
            }
            if (mode == CsvImportMode.CARDS_ONLY && studentNumber.isNotEmpty() && existing.none { it.studentNumber == studentNumber }) {
                errors += "找不到這個學號"
            }
            if (mode != CsvImportMode.REPLACE && normalized != null) {
                val owner = existing.firstOrNull { CardNumber.normalize(it.cardNumber) == normalized }
                if (owner != null && owner.studentNumber != studentNumber) errors += "卡號已屬於 ${owner.chineseName}"
            }
            rows += CsvPreviewRow(lineNumber, studentNumber, chineseName, englishName, className, rawCard, normalized, errors)
        }
        if (rows.isEmpty()) rows += emptyError(1, "沒有學生資料列")
        return CsvPreview(rows)
    }

    fun apply(preview: CsvPreview, roster: SampleRoster, mode: CsvImportMode): SampleRoster {
        val valid = preview.validRows
        return when (mode) {
            CsvImportMode.REPLACE -> SampleRoster(
                roster.schoolName,
                valid.mapIndexed { index, row ->
                    Student(
                        id = "S%03d".format(index + 1),
                        studentNumber = row.studentNumber,
                        chineseName = row.chineseName,
                        englishName = row.englishName,
                        className = row.className,
                        cardNumber = row.normalizedCard ?: row.rawCard,
                    )
                },
            )
            CsvImportMode.UPSERT -> {
                val students = roster.students.toMutableList()
                valid.forEach { row ->
                    val index = students.indexOfFirst { it.studentNumber == row.studentNumber }
                    if (index >= 0) {
                        val current = students[index]
                        students[index] = current.copy(
                            chineseName = row.chineseName,
                            englishName = row.englishName,
                            className = row.className,
                            cardNumber = row.normalizedCard ?: row.rawCard,
                        )
                    } else {
                        students += Student(
                            UUID.randomUUID().toString(),
                            row.studentNumber,
                            row.chineseName,
                            row.englishName,
                            row.className,
                            row.normalizedCard ?: row.rawCard,
                        )
                    }
                }
                SampleRoster(roster.schoolName, students)
            }
            CsvImportMode.CARDS_ONLY -> {
                val students = roster.students.toMutableList()
                valid.forEach { row ->
                    val index = students.indexOfFirst { it.studentNumber == row.studentNumber }
                    if (index >= 0) {
                        students[index] = students[index].copy(cardNumber = row.normalizedCard ?: row.rawCard)
                    }
                }
                SampleRoster(roster.schoolName, students)
            }
        }
    }

    fun rosterCsv(students: List<Student>): String {
        return buildString {
            appendLine("學號,中文姓名,英文姓名,班別,卡號")
            students.forEach {
                appendLine(listOf(it.studentNumber, it.chineseName, it.englishName, it.className, it.cardNumber).joinToString(","))
            }
        }
    }

    fun attendanceCsv(students: List<Student>, records: List<TapRecord>): String {
        val byId = students.associateBy { it.id }
        val formatter = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.TRADITIONAL_CHINESE)
        return buildString {
            appendLine("時間,卡號,學號,中文姓名,英文姓名,班別,結果")
            records.forEach { record ->
                val student = record.studentId?.let { byId[it] }
                val outcome = when (record.outcome) {
                    TapOutcome.SUCCESS -> "成功"
                    TapOutcome.DUPLICATE -> "重複"
                    TapOutcome.UNKNOWN -> "未登記"
                }
                appendLine(
                    listOf(
                        formatter.format(Date(record.timestampMillis)),
                        record.cardNumber,
                        student?.studentNumber.orEmpty(),
                        student?.chineseName.orEmpty(),
                        student?.englishName.orEmpty(),
                        student?.className.orEmpty(),
                        outcome,
                    ).joinToString(",")
                )
            }
        }
    }

    fun fileName(prefix: String, now: Long = System.currentTimeMillis()): String {
        return "${prefix}_${SimpleDateFormat("yyyy-MM-dd_HHmm", Locale.US).format(Date(now))}.csv"
    }

    private fun emptyError(line: Int, message: String) = CsvPreviewRow(line, "", "", "", "", "", null, listOf(message))

    private fun columnIndex(headers: List<String>): Map<String, Int> {
        val map = mutableMapOf<String, Int>()
        headers.forEachIndexed { index, header ->
            when (header) {
                "學號", "studentnumber", "student_number", "student no", "studentno" -> map["studentNumber"] = index
                "中文姓名", "中文名", "chinesename", "chinese_name", "name" -> map["chineseName"] = index
                "英文姓名", "英文名", "englishname", "english_name" -> map["englishName"] = index
                "班別", "班", "classname", "class_name", "class" -> map["className"] = index
                "卡號", "cardnumber", "card_number", "card" -> map["cardNumber"] = index
            }
        }
        return map
    }

    private fun split(line: String): List<String> {
        val result = mutableListOf<String>()
        val current = StringBuilder()
        var inQuotes = false
        line.forEach { character ->
            when {
                character == '"' -> inQuotes = !inQuotes
                character == ',' && !inQuotes -> {
                    result += current.toString()
                    current.clear()
                }
                else -> current.append(character)
            }
        }
        result += current.toString()
        return result
    }
}

object PhotoFileName {
    const val DEFAULT_RULE = "{學號}.jpg"

    fun expectedName(rule: String, student: Student): String {
        return rule
            .replace("{學號}", student.studentNumber)
            .replace("{班別}", student.className)
            .replace("{中文姓名}", student.chineseName)
            .replace("{英文姓名}", student.englishName)
            .replace("{卡號}", student.cardNumber)
    }
}

enum class StaffProtectedAction(val title: String) {
    IMPORT("匯入"),
    EXPORT("匯出"),
    DELETE("刪除學生"),
    EDIT("編輯學生資料"),
}
