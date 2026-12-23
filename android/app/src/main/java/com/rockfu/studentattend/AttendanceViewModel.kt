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

enum class StaffPage {
    HOME,
    STATS,
    STUDENTS,
    EDITOR,
    IMPORT,
    EXPORT,
    SECURITY,
}

enum class ExportKind { TODAY, ROSTER }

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
    val students: List<Student> = emptyList(),
    val staffPage: StaffPage = StaffPage.HOME,
    val studentQuery: String = "",
    val editor: Student? = null,
    val editorError: String? = null,
    val bindingCard: Boolean = false,
    val importText: String = "",
    val importMode: CsvImportMode = CsvImportMode.UPSERT,
    val importPreview: CsvPreview? = null,
    val exportKind: ExportKind = ExportKind.TODAY,
    val exportText: String = "",
    val exportName: String = "",
    val idleLockSeconds: Int = StaffSettingsStore.DEFAULT_IDLE,
    val photoRule: String = PhotoFileName.DEFAULT_RULE,
    val deviceName: String = "Android",
    val drivePhotoLink: String = "",
    val googleSheetLink: String = "",
    val importingRemote: Boolean = false,
    val pinFlags: Map<StaffProtectedAction, Boolean> = emptyMap(),
    val pendingAction: StaffProtectedAction? = null,
    val actionPin: String = "",
    val actionPinError: String? = null,
    val staffMessage: String? = null,
)

class AttendanceViewModel(
    private val store: AttendanceStore,
    private val settings: StaffSettingsStore,
    private val rosterStore: RosterStore,
    private val photoDir: java.io.File,
    private val idleDelayMs: Long = 4_000L,
) : ViewModel() {
    private val _uiState = MutableStateFlow(
        AttendanceUiState(
            schoolName = settings.schoolName(rosterStore.roster.schoolName),
            arrivedCount = store.uniqueArrivedCountToday(),
            rosterCount = rosterStore.roster.students.size,
            lateTime = settings.lateTime,
            students = rosterStore.roster.students,
            idleLockSeconds = settings.idleLockSeconds,
            photoRule = settings.photoRule,
            deviceName = settings.deviceName,
            drivePhotoLink = settings.drivePhotoLink,
            googleSheetLink = settings.googleSheetLink,
            pinFlags = StaffProtectedAction.entries.associateWith { settings.requiresPin(it) },
        )
    )
    val uiState: StateFlow<AttendanceUiState> = _uiState

    private var idleJob: Job? = null
    private var staffIdleJob: Job? = null
    private var pendingHandler: (() -> Unit)? = null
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
        _uiState.update { it.copy(staffGate = StaffGate.PIN, pinInput = "", pinError = null, testFieldFocused = false) }
    }

    fun cancelStaffPin() {
        _uiState.update { it.copy(staffGate = StaffGate.LOCKED, pinInput = "", pinError = null) }
    }

    fun appendPinDigit(digit: String) {
        _uiState.update { state ->
            if (state.pendingAction != null) {
                if (state.actionPin.length >= 8) state else state.copy(actionPin = state.actionPin + digit, actionPinError = null)
            } else if (state.pinInput.length >= 8) {
                state
            } else {
                state.copy(pinInput = state.pinInput + digit, pinError = null)
            }
        }
    }

    fun submitStaffPin() {
        val state = _uiState.value
        if (state.pendingAction != null) {
            submitActionPin()
            return
        }
        if (settings.matches(state.pinInput)) {
            _uiState.update {
                it.copy(
                    staffGate = StaffGate.SETTINGS,
                    pinInput = "",
                    pinError = null,
                    staffPage = StaffPage.HOME,
                    arrivedCount = store.uniqueArrivedCountToday(),
                    rosterCount = it.students.size,
                )
            }
            bumpStaffActivity()
        } else {
            _uiState.update { it.copy(pinInput = "", pinError = "PIN 不正確") }
        }
    }

    fun lockStaffSettings() {
        staffIdleJob?.cancel()
        pendingHandler = null
        _uiState.update {
            it.copy(
                staffGate = StaffGate.LOCKED,
                pinInput = "",
                pinError = null,
                staffPage = StaffPage.HOME,
                bindingCard = false,
                pendingAction = null,
                schoolName = settings.schoolName(rosterStore.roster.schoolName),
                lateTime = settings.lateTime,
                idleLockSeconds = settings.idleLockSeconds,
                photoRule = settings.photoRule,
                deviceName = settings.deviceName,
                drivePhotoLink = settings.drivePhotoLink,
                googleSheetLink = settings.googleSheetLink,
            )
        }
    }

    fun bumpStaffActivity() {
        staffIdleJob?.cancel()
        val seconds = settings.idleLockSeconds
        if (_uiState.value.staffGate != StaffGate.SETTINGS || seconds <= 0) return
        staffIdleJob = viewModelScope.launch {
            delay(seconds * 1_000L)
            lockStaffSettings()
        }
    }

    fun updateSchoolName(name: String) {
        settings.setSchoolName(name)
        _uiState.update { it.copy(schoolName = settings.schoolName(rosterStore.roster.schoolName)) }
        bumpStaffActivity()
    }

    fun updateLateTime(value: String) {
        settings.setLateTime(value)
        _uiState.update { it.copy(lateTime = settings.lateTime) }
        bumpStaffActivity()
    }

    fun updatePhotoRule(value: String) {
        settings.setPhotoRule(value)
        _uiState.update { it.copy(photoRule = settings.photoRule) }
        bumpStaffActivity()
    }

    fun updateDeviceName(value: String) {
        settings.setDeviceName(value)
        _uiState.update { it.copy(deviceName = settings.deviceName) }
        bumpStaffActivity()
    }

    fun updateDrivePhotoLink(value: String) {
        settings.setDrivePhotoLink(value)
        _uiState.update { it.copy(drivePhotoLink = settings.drivePhotoLink) }
        bumpStaffActivity()
    }

    fun updateGoogleSheetLink(value: String) {
        settings.setGoogleSheetLink(value)
        _uiState.update { it.copy(googleSheetLink = settings.googleSheetLink) }
        bumpStaffActivity()
    }

    fun importGoogleSheet() {
        _uiState.update { it.copy(importingRemote = true, staffMessage = "正在讀取 Google Sheet…") }
        viewModelScope.launch {
            val result = runCatching {
                kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) {
                    GoogleSheetImport.csvText(_uiState.value.googleSheetLink)
                }
            }
            _uiState.update { it.copy(importingRemote = false) }
            result.fold(
                onSuccess = { previewImportText(it) },
                onFailure = { showStaffMessage(it.message ?: "未能下載 Google Sheet") },
            )
        }
    }

    fun importDrivePhotos() {
        _uiState.update { it.copy(importingRemote = true, staffMessage = "正在讀取 Drive…") }
        viewModelScope.launch {
            val result = runCatching {
                kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) {
                    DrivePhotoImport.files(_uiState.value.drivePhotoLink)
                }
            }
            _uiState.update { it.copy(importingRemote = false) }
            result.fold(
                onSuccess = { files ->
                    importPhotoFiles(files)
                    if (_uiState.value.staffMessage?.startsWith("已配對 0") == true) {
                        showStaffMessage("已下載相片，但檔名未配對到學生。請把相片檔名改成相片檔名規則，例如 2026001.jpg。${_uiState.value.staffMessage}")
                    }
                },
                onFailure = { showStaffMessage(it.message ?: "未能下載 Google Drive 相片") },
            )
        }
    }

    fun updateIdleLock(value: Int) {
        settings.setIdleLockSeconds(value)
        _uiState.update { it.copy(idleLockSeconds = settings.idleLockSeconds) }
        bumpStaffActivity()
    }

    fun setRequiresPin(action: StaffProtectedAction, required: Boolean) {
        settings.setRequiresPin(action, required)
        _uiState.update { it.copy(pinFlags = StaffProtectedAction.entries.associateWith { item -> settings.requiresPin(item) }) }
        bumpStaffActivity()
    }

    fun changePin(current: String, newPin: String, confirm: String): String? {
        if (!settings.matches(current)) return "目前 PIN 不正確"
        val digits = newPin.filter { it.isDigit() }
        if (digits.length !in 4..8) return "新 PIN 要 4 至 8 位數字"
        if (digits != confirm.filter { it.isDigit() }) return "兩次新 PIN 不一致"
        settings.setPin(digits)
        bumpStaffActivity()
        return null
    }

    fun openPage(page: StaffPage) {
        _uiState.update { it.copy(staffPage = page, staffMessage = null) }
        bumpStaffActivity()
    }

    fun requestProtected(action: StaffProtectedAction, perform: () -> Unit) {
        bumpStaffActivity()
        if (settings.requiresPin(action)) {
            pendingHandler = perform
            _uiState.update { it.copy(pendingAction = action, actionPin = "", actionPinError = null) }
        } else {
            perform()
        }
    }

    fun submitActionPin() {
        if (settings.matches(_uiState.value.actionPin)) {
            val handler = pendingHandler
            pendingHandler = null
            _uiState.update { it.copy(pendingAction = null, actionPin = "", actionPinError = null) }
            handler?.invoke()
        } else {
            _uiState.update { it.copy(actionPin = "", actionPinError = "PIN 不正確") }
        }
    }

    fun cancelActionPin() {
        pendingHandler = null
        _uiState.update { it.copy(pendingAction = null, actionPin = "", actionPinError = null) }
    }

    fun setStudentQuery(query: String) {
        _uiState.update { it.copy(studentQuery = query) }
        bumpStaffActivity()
    }

    fun filteredStudents(): List<Student> {
        val query = _uiState.value.studentQuery.trim()
        if (query.isEmpty()) return _uiState.value.students
        return _uiState.value.students.filter {
            it.chineseName.contains(query, true) ||
                it.englishName.contains(query, true) ||
                it.className.contains(query, true) ||
                it.studentNumber.contains(query, true) ||
                it.cardNumber.contains(query)
        }
    }

    fun beginAddStudent() {
        requestProtected(StaffProtectedAction.EDIT) {
            _uiState.update {
                it.copy(
                    staffPage = StaffPage.EDITOR,
                    editor = Student(UUID.randomUUID().toString(), "", "", "", "", ""),
                    editorError = null,
                    bindingCard = false,
                )
            }
        }
    }

    fun beginEdit(student: Student) {
        requestProtected(StaffProtectedAction.EDIT) {
            _uiState.update { it.copy(staffPage = StaffPage.EDITOR, editor = student, editorError = null, bindingCard = false) }
        }
    }

    fun updateEditor(transform: (Student) -> Student) {
        _uiState.update { state -> state.editor?.let { state.copy(editor = transform(it)) } ?: state }
        bumpStaffActivity()
    }

    fun startBindingCard() {
        _uiState.update { it.copy(bindingCard = true, staffMessage = "請拍新卡，或輸入卡號") }
        bumpStaffActivity()
    }

    fun saveEditor() {
        val editor = _uiState.value.editor ?: return
        val error = saveStudent(editor)
        if (error == null) {
            _uiState.update { it.copy(staffPage = StaffPage.STUDENTS, editor = null, bindingCard = false, editorError = null) }
        } else {
            _uiState.update { it.copy(editorError = error) }
        }
    }

    fun saveStudent(student: Student): String? {
        val next = student.copy(
            chineseName = student.chineseName.trim(),
            englishName = student.englishName.trim(),
            className = student.className.trim(),
            studentNumber = student.studentNumber.trim(),
        )
        if (next.chineseName.isEmpty()) return "請輸入中文姓名"
        if (next.className.isEmpty()) return "請輸入班別"
        if (next.studentNumber.isEmpty()) return "請輸入學號"
        val card = CardNumber.normalize(next.cardNumber) ?: return "請輸入卡號"
        val saved = next.copy(cardNumber = card)
        val others = rosterStore.roster.students.filter { it.id != saved.id }
        if (others.any { it.studentNumber == saved.studentNumber }) return "學號已存在"
        if (others.any { CardNumber.normalize(it.cardNumber) == card }) return "卡號已屬於其他學生"
        val students = rosterStore.roster.students.toMutableList()
        val index = students.indexOfFirst { it.id == saved.id }
        if (index >= 0) students[index] = saved else students += saved
        rosterStore.replace(SampleRoster(rosterStore.roster.schoolName, students))
        publishRoster()
        return null
    }

    fun deleteStudent(student: Student) {
        val students = rosterStore.roster.students.filter { it.id != student.id }
        rosterStore.replace(SampleRoster(rosterStore.roster.schoolName, students))
        publishRoster()
    }

    fun setImportMode(mode: CsvImportMode) {
        _uiState.update { it.copy(importMode = mode) }
    }

    fun previewImportText(text: String) {
        val preview = RosterCSV.parse(text, _uiState.value.students, _uiState.value.importMode)
        _uiState.update { it.copy(importText = text, importPreview = preview, staffPage = StaffPage.IMPORT, staffMessage = null) }
        bumpStaffActivity()
    }

    fun showStaffMessage(message: String) {
        _uiState.update { it.copy(staffMessage = message) }
        bumpStaffActivity()
    }

    fun importPhotoFiles(files: List<Pair<String, ByteArray>>) {
        photoDir.mkdirs()
        var matched = 0
        val unmatched = mutableListOf<String>()
        val students = rosterStore.roster.students.toMutableList()
        files.forEach { (name, data) ->
            val index = students.indexOfFirst {
                PhotoFileName.expectedName(_uiState.value.photoRule, it).equals(name, ignoreCase = true)
            }
            if (index >= 0) {
                val fileName = "${students[index].id}.jpg"
                java.io.File(photoDir, fileName).writeBytes(data)
                students[index] = students[index].copy(photoFileName = fileName)
                matched += 1
            } else {
                unmatched += name
            }
        }
        rosterStore.replace(SampleRoster(rosterStore.roster.schoolName, students))
        publishRoster()
        val summary = if (files.isEmpty()) {
            "ZIP 入面沒有相片。"
        } else if (unmatched.isEmpty()) {
            "已配對 $matched 張相片。"
        } else {
            "已配對 $matched 張。未配對：${unmatched.joinToString("、")}"
        }
        _uiState.update { it.copy(staffMessage = summary) }
        bumpStaffActivity()
    }

    fun classStatistics(): SchoolAttendanceStat {
        return ClassStatistics.build(_uiState.value.students, store.arrivedStudentIds())
    }

    fun applyImport() {
        val preview = _uiState.value.importPreview ?: return
        rosterStore.backup()
        rosterStore.replace(RosterCSV.apply(preview, rosterStore.roster, _uiState.value.importMode))
        publishRoster()
        _uiState.update { it.copy(staffPage = StaffPage.HOME, importPreview = null, staffMessage = "已匯入 ${preview.validRows.size} 行") }
    }

    fun prepareExport(kind: ExportKind) {
        val payload = if (kind == ExportKind.TODAY) {
            RosterCSV.fileName("考勤") to RosterCSV.attendanceCsv(_uiState.value.students, store.recordsToday())
        } else {
            RosterCSV.fileName("名單") to RosterCSV.rosterCsv(_uiState.value.students)
        }
        _uiState.update { it.copy(exportKind = kind, exportName = payload.first, exportText = payload.second, staffPage = StaffPage.EXPORT) }
        bumpStaffActivity()
    }

    fun submitRawCard(raw: String) {
        val state = _uiState.value
        if (state.bindingCard) {
            val card = CardNumber.normalize(raw)
            if (card != null) {
                _uiState.update { current ->
                    current.copy(
                        editor = current.editor?.copy(cardNumber = card),
                        bindingCard = false,
                        staffMessage = "已讀取卡號 $card",
                    )
                }
            }
            return
        }
        if (state.staffGate != StaffGate.LOCKED) return
        val card = CardNumber.normalize(raw) ?: run {
            show(AttendanceDisplay.Invalid("請輸入卡號"))
            return
        }
        process(card)
    }

    private fun publishRoster() {
        val students = rosterStore.roster.students
        _uiState.update {
            it.copy(
                students = students,
                rosterCount = students.size,
                arrivedCount = store.uniqueArrivedCountToday(),
            )
        }
        bumpStaffActivity()
    }

    private fun studentsByCard(): Map<String, Student> {
        return _uiState.value.students.mapNotNull { student ->
            CardNumber.normalize(student.cardNumber)?.let { it to student }
        }.toMap()
    }

    private fun process(cardNumber: String, now: Long = System.currentTimeMillis()) {
        val student = studentsByCard()[cardNumber]
        if (student != null) {
            val first = store.firstSuccessToday(student.id, now)
            if (first != null) {
                store.append(TapRecord(UUID.randomUUID().toString(), cardNumber, student.id, now, TapOutcome.DUPLICATE))
                tone.startTone(ToneGenerator.TONE_PROP_NACK, 180)
                show(AttendanceDisplay.Duplicate(student, first.timestampMillis))
            } else {
                store.append(TapRecord(UUID.randomUUID().toString(), cardNumber, student.id, now, TapOutcome.SUCCESS))
                tone.startTone(ToneGenerator.TONE_PROP_ACK, 180)
                show(AttendanceDisplay.Success(student, now))
            }
        } else {
            store.append(TapRecord(UUID.randomUUID().toString(), cardNumber, null, now, TapOutcome.UNKNOWN))
            tone.startTone(ToneGenerator.TONE_CDMA_ABBR_ALERT, 250)
            show(AttendanceDisplay.Unknown(cardNumber))
        }
        _uiState.update { it.copy(arrivedCount = store.uniqueArrivedCountToday(now), rosterCount = it.students.size) }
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
        private val store: AttendanceStore,
        private val settings: StaffSettingsStore,
        private val rosterStore: RosterStore,
        private val photoDir: java.io.File,
    ) : ViewModelProvider.Factory {
        @Suppress("UNCHECKED_CAST")
        override fun <T : ViewModel> create(modelClass: Class<T>): T {
            return AttendanceViewModel(store, settings, rosterStore, photoDir) as T
        }
    }
}
