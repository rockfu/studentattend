package com.rockfu.studentattend

object CardNumber {
    fun normalize(raw: String): String? {
        val digits = raw.filter { it.isDigit() }
        if (digits.isEmpty()) return null
        if (digits.length == 10) return digits
        if (digits.length < 10) return digits.padStart(10, '0')
        return digits.takeLast(10)
    }
}
