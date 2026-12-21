package com.rockfu.studentattend

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.Calendar

class AttendanceStore(
    private val file: File,
) {
    private val records = mutableListOf<TapRecord>()

    init {
        records += read()
    }

    fun firstSuccessToday(studentId: String, nowMillis: Long = System.currentTimeMillis()): TapRecord? {
        return recordsTodayInternal(nowMillis).firstOrNull {
            it.studentId == studentId && it.outcome == TapOutcome.SUCCESS
        }
    }

    fun recordsToday(nowMillis: Long = System.currentTimeMillis()): List<TapRecord> = recordsTodayInternal(nowMillis)

    fun uniqueArrivedCountToday(nowMillis: Long = System.currentTimeMillis()): Int {
        return arrivedStudentIds(nowMillis).size
    }

    fun arrivedStudentIds(nowMillis: Long = System.currentTimeMillis()): Set<String> {
        return recordsTodayInternal(nowMillis)
            .filter { it.outcome == TapOutcome.SUCCESS || it.outcome == TapOutcome.DUPLICATE }
            .mapNotNull { it.studentId }
            .toSet()
    }

    fun append(record: TapRecord) {
        records += record
        persist()
    }

    private fun recordsTodayInternal(nowMillis: Long): List<TapRecord> {
        return records.filter { isSameDay(it.timestampMillis, nowMillis) }
    }

    private fun persist() {
        val array = JSONArray()
        records.forEach { record ->
            array.put(
                JSONObject()
                    .put("id", record.id)
                    .put("cardNumber", record.cardNumber)
                    .put("studentId", record.studentId)
                    .put("timestampMillis", record.timestampMillis)
                    .put("outcome", record.outcome.name)
            )
        }
        file.writeText(array.toString())
    }

    private fun read(): List<TapRecord> {
        if (!file.exists()) return emptyList()
        val array = JSONArray(file.readText())
        return buildList {
            for (index in 0 until array.length()) {
                val item = array.getJSONObject(index)
                add(
                    TapRecord(
                        id = item.getString("id"),
                        cardNumber = item.getString("cardNumber"),
                        studentId = item.optString("studentId").ifBlank { null },
                        timestampMillis = item.getLong("timestampMillis"),
                        outcome = TapOutcome.valueOf(item.getString("outcome")),
                    )
                )
            }
        }
    }

    companion object {
        fun from(context: Context): AttendanceStore {
            return AttendanceStore(File(context.filesDir, "tap-records.json"))
        }

        private fun isSameDay(first: Long, second: Long): Boolean {
            val left = Calendar.getInstance().apply { timeInMillis = first }
            val right = Calendar.getInstance().apply { timeInMillis = second }
            return left.get(Calendar.YEAR) == right.get(Calendar.YEAR) &&
                left.get(Calendar.DAY_OF_YEAR) == right.get(Calendar.DAY_OF_YEAR)
        }
    }
}
