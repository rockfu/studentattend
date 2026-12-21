package com.rockfu.studentattend

import android.content.Context
import android.content.SharedPreferences

class StaffSettingsStore(
    private val prefs: SharedPreferences,
) {
    val pin: String
        get() = prefs.getString(KEY_PIN, null)?.trim().orEmpty().ifEmpty { DEFAULT_PIN }

    fun schoolName(fallback: String): String {
        return prefs.getString(KEY_SCHOOL_NAME, null)?.trim().orEmpty().ifEmpty { fallback }
    }

    fun setSchoolName(name: String) {
        prefs.edit().putString(KEY_SCHOOL_NAME, name.trim()).apply()
    }

    val lateTime: String
        get() = prefs.getString(KEY_LATE_TIME, null)?.trim().orEmpty().ifEmpty { DEFAULT_LATE_TIME }

    fun setLateTime(value: String) {
        prefs.edit().putString(KEY_LATE_TIME, value).apply()
    }

    fun matches(candidate: String): Boolean = candidate == pin

    companion object {
        const val DEFAULT_PIN = "1234"
        const val DEFAULT_LATE_TIME = "08:15"
        private const val KEY_PIN = "staff.pin"
        private const val KEY_SCHOOL_NAME = "staff.schoolName"
        private const val KEY_LATE_TIME = "staff.lateTime"

        fun from(context: Context): StaffSettingsStore {
            return StaffSettingsStore(context.getSharedPreferences("staff-settings", Context.MODE_PRIVATE))
        }
    }
}
