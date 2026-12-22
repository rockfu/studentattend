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

    fun setPin(pin: String) {
        prefs.edit().putString(KEY_PIN, pin).apply()
    }

    val idleLockSeconds: Int
        get() = if (prefs.contains(KEY_IDLE)) prefs.getInt(KEY_IDLE, DEFAULT_IDLE) else DEFAULT_IDLE

    fun setIdleLockSeconds(value: Int) {
        prefs.edit().putInt(KEY_IDLE, value.coerceAtLeast(0)).apply()
    }

    val photoRule: String
        get() = prefs.getString(KEY_PHOTO_RULE, null)?.trim().orEmpty().ifEmpty { PhotoFileName.DEFAULT_RULE }

    fun setPhotoRule(value: String) {
        prefs.edit().putString(KEY_PHOTO_RULE, value.trim()).apply()
    }

    val deviceName: String
        get() = prefs.getString(KEY_DEVICE, null)?.trim().orEmpty().ifEmpty { "Android" }

    fun setDeviceName(value: String) {
        prefs.edit().putString(KEY_DEVICE, value.trim()).apply()
    }

    val drivePhotoLink: String
        get() = prefs.getString(KEY_DRIVE_LINK, null)?.trim().orEmpty()

    fun setDrivePhotoLink(value: String) {
        prefs.edit().putString(KEY_DRIVE_LINK, value.trim()).apply()
    }

    val googleSheetLink: String
        get() = prefs.getString(KEY_SHEET_LINK, null)?.trim().orEmpty()

    fun setGoogleSheetLink(value: String) {
        prefs.edit().putString(KEY_SHEET_LINK, value.trim()).apply()
    }

    fun requiresPin(action: StaffProtectedAction): Boolean {
        val key = pinFlagKey(action)
        return if (prefs.contains(key)) prefs.getBoolean(key, true) else true
    }

    fun setRequiresPin(action: StaffProtectedAction, required: Boolean) {
        prefs.edit().putBoolean(pinFlagKey(action), required).apply()
    }

    fun matches(candidate: String): Boolean = candidate == pin

    private fun pinFlagKey(action: StaffProtectedAction) = "staff.requirePin.${action.name}"

    companion object {
        const val DEFAULT_PIN = "1234"
        const val DEFAULT_LATE_TIME = "08:15"
        const val DEFAULT_IDLE = 120
        private const val KEY_PIN = "staff.pin"
        private const val KEY_SCHOOL_NAME = "staff.schoolName"
        private const val KEY_LATE_TIME = "staff.lateTime"
        private const val KEY_IDLE = "staff.idleLockSeconds"
        private const val KEY_PHOTO_RULE = "staff.photoRule"
        private const val KEY_DEVICE = "staff.deviceName"
        private const val KEY_DRIVE_LINK = "staff.drivePhotoLink"
        private const val KEY_SHEET_LINK = "staff.googleSheetLink"

        fun from(context: Context): StaffSettingsStore {
            return StaffSettingsStore(context.getSharedPreferences("staff-settings", Context.MODE_PRIVATE))
        }
    }
}
