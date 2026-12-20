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

data class AttendanceUiState(
    val schoolName: String,
    val display: AttendanceDisplay = AttendanceDisplay.Idle,
    val arrivedCount: Int = 0,
    val rosterCount: Int = 0,
    val testCardNumber: String = "",
    val testFieldFocused: Boolean = false,
)

class AttendanceViewModel(
    private val roster: SampleRoster,
    private val store: AttendanceStore,
    private val idleDelayMs: Long = 4_000L,
) : ViewModel() {
    private val studentsByCard = roster.students.mapNotNull { student ->
        CardNumber.normalize(student.cardNumber)?.let { it to student }
    }.toMap()

    private val _uiState = MutableStateFlow(
        AttendanceUiState(
            schoolName = roster.schoolName,
            arrivedCount = store.uniqueArrivedCountToday(),
            rosterCount = roster.students.size,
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

    fun submitRawCard(raw: String) {
        val card = CardNumber.normalize(raw)
        if (card == null) {
            show(AttendanceDisplay.Invalid("請輸入 10 位卡號"))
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
    ) : ViewModelProvider.Factory {
        @Suppress("UNCHECKED_CAST")
        override fun <T : ViewModel> create(modelClass: Class<T>): T {
            return AttendanceViewModel(roster, store) as T
        }
    }
}
