package com.rockfu.studentattend

import android.content.Context
import org.json.JSONObject

object SampleRosterLoader {
    fun load(context: Context): SampleRoster {
        val json = context.assets.open("sample-roster.json").bufferedReader().use { it.readText() }
        return parse(json)
    }

    fun parse(json: String): SampleRoster {
        val root = JSONObject(json)
        val studentsJson = root.getJSONArray("students")
        val students = buildList {
            for (index in 0 until studentsJson.length()) {
                val item = studentsJson.getJSONObject(index)
                add(
                    Student(
                        id = item.getString("id"),
                        studentNumber = item.getString("studentNumber"),
                        chineseName = item.getString("chineseName"),
                        englishName = item.getString("englishName"),
                        className = item.getString("className"),
                        cardNumber = item.getString("cardNumber"),
                        photoFileName = item.optString("photoFileName").ifBlank { null },
                    )
                )
            }
        }
        return SampleRoster(
            schoolName = root.getString("schoolName"),
            students = students,
        )
    }
}
