package com.rockfu.studentattend

import android.media.AudioManager
import android.media.ToneGenerator
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import java.util.UUID

enum class StaffGate {
    LOCKED,
    PIN,
    SETTINGS,
}

data class AttendanceUiState(
    val schoolName: String,
    val display: AttendanceDisplay = AttendanceDisplay.Idle,
    val arrivedCount: Int = 0,
    val rosterCount: Int = 0,
    val testCardNumber: String = "",
    val testFieldFocused: Boolean = false,
    val staffGate: StaffGate = StaffGate.LOCKED,
    val pinInput: String = "",
    val pinError: String? = null,
    val lateTime: String = StaffSettingsStore.DEFAULT_LATE_TIME,
)

class AttendanceViewModel(
    private val roster: SampleRoster,
    private val store: AttendanceStore,
    private val settings: StaffSettingsStore,
    private val idleDelayMs: Long = 4_000L,
) : ViewModel() {
    private val studentsByCard = roster.students.mapNotNull { student ->
        CardNumber.normalize(student.cardNumber)?.let { it to student }
    }.toMap()

    private val _uiState = MutableStateFlow(
        AttendanceUiState(
            schoolName = settings.schoolName(roster.schoolName),
            arrivedCount = store.uniqueArrivedCountToday(),
            rosterCount = roster.students.size,
            lateTime = settings.lateTime,
        )
    )
    val uiState: StateFlow<AttendanceUiState> = _uiState

    private var idleJob: Job? = null
    private val tone = ToneGenerator(AudioManager.STREAM_NOTIFICATION, 80)

    fun onTestCardNumberChange(value: String) {
        _uiState.update { it.copy(testCardNumber = value.filter { ch -> ch.isDigit() }.take(16)) }
    }

    fun onTestFieldFocusChanged(focused: Boolean) {
        _uiState.update { it.copy(testFieldFocused = focused) }
    }

    fun submitTestField() {
        val raw = _uiState.value.testCardNumber
        _uiState.update { it.copy(testCardNumber = "", testFieldFocused = false) }
        submitRawCard(raw)
    }

    fun openStaffPin() {
        _uiState.update {
            it.copy(staffGate = StaffGate.PIN, pinInput = "", pinError = null, testFieldFocused = false)
        }
    }

    fun cancelStaffPin() {
        _uiState.update { it.copy(staffGate = StaffGate.LOCKED, pinInput = "", pinError = null) }
    }

    fun appendPinDigit(digit: String) {
        _uiState.update { state ->
            if (state.pinInput.length >= 8) state else state.copy(pinInput = state.pinInput + digit, pinError = null)
        }
    }

    fun submitStaffPin() {
        val candidate = _uiState.value.pinInput
        if (settings.matches(candidate)) {
            _uiState.update {
                it.copy(
                    staffGate = StaffGate.SETTINGS,
                    pinInput = "",
                    pinError = null,
                    arrivedCount = store.uniqueArrivedCountToday(),
                    rosterCount = roster.students.size,
                )
            }
        } else {
            _uiState.update { it.copy(pinInput = "", pinError = "PIN 不正確") }
        }
    }

    fun lockStaffSettings() {
        _uiState.update {
            it.copy(
                staffGate = StaffGate.LOCKED,
                pinInput = "",
                pinError = null,
                schoolName = settings.schoolName(roster.schoolName),
                lateTime = settings.lateTime,
            )
        }
    }

    fun updateSchoolName(name: String) {
        settings.setSchoolName(name)
        _uiState.update { it.copy(schoolName = settings.schoolName(roster.schoolName)) }
    }

    fun updateLateTime(value: String) {
        settings.setLateTime(value)
        _uiState.update { it.copy(lateTime = settings.lateTime) }
    }

    fun submitRawCard(raw: String) {
        if (_uiState.value.staffGate != StaffGate.LOCKED) return
        val card = CardNumber.normalize(raw)
        if (card == null) {
            show(AttendanceDisplay.Invalid("請輸入卡號"))
            return
        }
        process(card)
    }

    private fun process(cardNumber: String, now: Long = System.currentTimeMillis()) {
        val student = studentsByCard[cardNumber]
        if (student != null) {
            val first = store.firstSuccessToday(student.id, now)
            if (first != null) {
                store.append(
                    TapRecord(UUID.randomUUID().toString(), cardNumber, student.id, now, TapOutcome.DUPLICATE)
                )
                tone.startTone(ToneGenerator.TONE_PROP_NACK, 180)
                show(AttendanceDisplay.Duplicate(student, first.timestampMillis))
            } else {
                store.append(
                    TapRecord(UUID.randomUUID().toString(), cardNumber, student.id, now, TapOutcome.SUCCESS)
                )
                tone.startTone(ToneGenerator.TONE_PROP_ACK, 180)
                show(AttendanceDisplay.Success(student, now))
            }
        } else {
            store.append(
                TapRecord(UUID.randomUUID().toString(), cardNumber, null, now, TapOutcome.UNKNOWN)
            )
            tone.startTone(ToneGenerator.TONE_CDMA_ABBR_ALERT, 250)
            show(AttendanceDisplay.Unknown(cardNumber))
        }
        _uiState.update {
            it.copy(
                arrivedCount = store.uniqueArrivedCountToday(now),
                rosterCount = roster.students.size,
            )
        }
    }

    private fun show(display: AttendanceDisplay) {
        _uiState.update { it.copy(display = display) }
        idleJob?.cancel()
        idleJob = viewModelScope.launch {
            delay(idleDelayMs)
            _uiState.update { it.copy(display = AttendanceDisplay.Idle) }
        }
    }

    override fun onCleared() {
        tone.release()
        super.onCleared()
    }

    class Factory(
        private val roster: SampleRoster,
        private val store: AttendanceStore,
        private val settings: StaffSettingsStore,
    ) : ViewModelProvider.Factory {
        @Suppress("UNCHECKED_CAST")
        override fun <T : ViewModel> create(modelClass: Class<T>): T {
            return AttendanceViewModel(roster, store, settings) as T
        }
    }
}
