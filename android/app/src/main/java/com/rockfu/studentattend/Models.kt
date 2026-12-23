package com.rockfu.studentattend

data class Student(
    val id: String,
    val studentNumber: String,
    val chineseName: String,
    val englishName: String,
    val className: String,
    val cardNumber: String,
    val photoFileName: String? = null,
)

data class SampleRoster(
    val schoolName: String,
    val students: List<Student>,
)

enum class TapOutcome {
    SUCCESS,
    DUPLICATE,
    UNKNOWN,
}

data class TapRecord(
    val id: String,
    val cardNumber: String,
    val studentId: String?,
    val timestampMillis: Long,
    val outcome: TapOutcome,
)

sealed class AttendanceDisplay {
    data object Idle : AttendanceDisplay()
    data class Success(val student: Student, val tappedAtMillis: Long) : AttendanceDisplay()
    data class Duplicate(val student: Student, val firstTappedAtMillis: Long) : AttendanceDisplay()
    data class Unknown(val cardNumber: String) : AttendanceDisplay()
    data class Invalid(val message: String) : AttendanceDisplay()
}
