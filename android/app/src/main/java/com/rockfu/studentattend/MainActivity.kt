package com.rockfu.studentattend

import android.os.Bundle
import android.view.KeyEvent
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import java.io.File

class MainActivity : ComponentActivity() {
    private val viewModel: AttendanceViewModel by viewModels {
        val seed = SampleRosterLoader.load(this)
        AttendanceViewModel.Factory(
            store = AttendanceStore.from(this),
            settings = StaffSettingsStore.from(this),
            rosterStore = RosterStore.from(this, seed),
            photoDir = File(filesDir, "student-photos"),
        )
    }

    private val hidBuffer = StringBuilder()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        WindowInsetsControllerCompat(window, window.decorView).apply {
            hide(WindowInsetsCompat.Type.systemBars())
            systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        }

        setContent {
            val state by viewModel.uiState.collectAsState()
            val rosterPicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
                if (uri == null) return@rememberLauncherForActivityResult
                try {
                    viewModel.previewImportText(SpreadsheetImport.csvText(this, uri))
                } catch (error: Exception) {
                    viewModel.showStaffMessage(error.message ?: "未能讀取這個檔案")
                }
            }
            val photoPicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
                if (uri == null) return@rememberLauncherForActivityResult
                try {
                    viewModel.importPhotoFiles(SpreadsheetImport.photoFiles(this, uri))
                } catch (error: Exception) {
                    viewModel.showStaffMessage(error.message ?: "未能讀取 ZIP")
                }
            }
            MaterialTheme {
                when (state.staffGate) {
                    StaffGate.PIN -> StaffPinScreen(
                        pin = state.pinInput,
                        errorMessage = state.pinError,
                        onDigit = viewModel::appendPinDigit,
                        onSubmit = viewModel::submitStaffPin,
                        onCancel = viewModel::cancelStaffPin,
                    )
                    StaffGate.SETTINGS -> StaffSettingsScreen(
                        state = state,
                        viewModel = viewModel,
                        onPickRosterFile = { rosterPicker.launch(SpreadsheetImport.rosterMimeTypes) },
                        onPickPhotoZip = { photoPicker.launch(arrayOf("application/zip", "application/x-zip-compressed")) },
                    )
                    StaffGate.LOCKED -> AttendanceScreen(
                        state = state,
                        onTestCardNumberChange = viewModel::onTestCardNumberChange,
                        onTestFieldFocusChanged = viewModel::onTestFieldFocusChanged,
                        onSubmitTestField = viewModel::submitTestField,
                        onOpenStaffSettings = viewModel::openStaffPin,
                        viewModel = viewModel,
                    )
                }
            }
        }
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val state = viewModel.uiState.value
        if (state.bindingCard) {
            if (event.action == KeyEvent.ACTION_DOWN) {
                when (event.keyCode) {
                    KeyEvent.KEYCODE_ENTER, KeyEvent.KEYCODE_NUMPAD_ENTER -> {
                        val value = hidBuffer.toString()
                        hidBuffer.clear()
                        if (value.isNotBlank()) viewModel.submitRawCard(value)
                        return true
                    }
                    else -> {
                        val unicode = event.unicodeChar
                        if (unicode != 0) {
                            hidBuffer.append(unicode.toChar())
                            return true
                        }
                    }
                }
            }
        }
        if (state.testFieldFocused || state.staffGate != StaffGate.LOCKED) {
            return super.dispatchKeyEvent(event)
        }
        if (event.action == KeyEvent.ACTION_DOWN) {
            when (event.keyCode) {
                KeyEvent.KEYCODE_ENTER, KeyEvent.KEYCODE_NUMPAD_ENTER -> {
                    val value = hidBuffer.toString()
                    hidBuffer.clear()
                    if (value.isNotBlank()) {
                        viewModel.submitRawCard(value)
                    }
                    return true
                }
                else -> {
                    val unicode = event.unicodeChar
                    if (unicode != 0) {
                        hidBuffer.append(unicode.toChar())
                        return true
                    }
                }
            }
        }
        return super.dispatchKeyEvent(event)
    }
}
