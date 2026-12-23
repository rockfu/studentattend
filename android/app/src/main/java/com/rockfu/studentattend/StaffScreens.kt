package com.rockfu.studentattend

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

private val StaffInk = Color(0xFF1F2E47)

@Composable
fun StaffPinScreen(
    pin: String,
    errorMessage: String?,
    onDigit: (String) -> Unit,
    onSubmit: () -> Unit,
    onCancel: () -> Unit,
) {
    val keys = listOf("1", "2", "3", "4", "5", "6", "7", "8", "9", "取消", "0", "確認")
    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(StaffInk)
            .padding(32.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        Text("職員設定", color = Color.White, fontSize = 36.sp, fontWeight = FontWeight.Bold)
        Spacer(Modifier.height(8.dp))
        Text("請輸入職員 PIN", color = Color.White.copy(alpha = 0.8f), fontSize = 20.sp)
        Spacer(Modifier.height(24.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
            repeat(4) { index ->
                Spacer(
                    modifier = Modifier
                        .size(18.dp)
                        .clip(CircleShape)
                        .background(if (index < pin.length) Color.White else Color.White.copy(alpha = 0.25f))
                )
            }
        }
        if (errorMessage != null) {
            Spacer(Modifier.height(12.dp))
            Text(errorMessage, color = Color(0xFFFFBFBF), fontSize = 18.sp, fontWeight = FontWeight.SemiBold)
        }
        Spacer(Modifier.height(28.dp))
        keys.chunked(3).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                row.forEach { key ->
                    Button(
                        onClick = {
                            when (key) {
                                "取消" -> onCancel()
                                "確認" -> onSubmit()
                                else -> onDigit(key)
                            }
                        },
                        modifier = Modifier
                            .width(110.dp)
                            .height(64.dp),
                    ) {
                        Text(key, fontSize = if (key.length > 1) 20.sp else 28.sp)
                    }
                }
            }
            Spacer(Modifier.height(12.dp))
        }
    }
}

@Composable
fun StaffSettingsScreen(
    state: AttendanceUiState,
    viewModel: AttendanceViewModel,
    onPickRosterFile: () -> Unit,
    onPickPhotoZip: () -> Unit,
) {
    if (state.pendingAction != null) {
        StaffPinScreen(
            pin = state.actionPin,
            errorMessage = state.actionPinError,
            onDigit = viewModel::appendPinDigit,
            onSubmit = viewModel::submitActionPin,
            onCancel = viewModel::cancelActionPin,
        )
        return
    }
    when (state.staffPage) {
        StaffPage.HOME -> StaffHome(state, viewModel, onPickRosterFile, onPickPhotoZip)
        StaffPage.STATS -> ClassStatisticsScreen(viewModel)
        StaffPage.STUDENTS -> StudentListScreen(state, viewModel)
        StaffPage.EDITOR -> StudentEditorScreen(state, viewModel)
        StaffPage.IMPORT -> ImportPreviewScreen(state, viewModel)
        StaffPage.EXPORT -> ExportPreviewScreen(state, viewModel)
        StaffPage.SECURITY -> SecurityScreen(state, viewModel)
    }
}

@Composable
private fun StaffHome(
    state: AttendanceUiState,
    viewModel: AttendanceViewModel,
    onPickRosterFile: () -> Unit,
    onPickPhotoZip: () -> Unit,
) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(Color(0xFFEDF4FA))
            .padding(24.dp)
            .verticalScroll(rememberScrollState()),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
            Text("職員設定", fontSize = 32.sp, fontWeight = FontWeight.Bold, color = StaffInk)
            Spacer(Modifier.weight(1f))
            Button(onClick = viewModel::lockStaffSettings) { Text("離開") }
        }
        Spacer(Modifier.height(20.dp))
        SettingsCard("今日統計") {
            PlaceholderButton("查看各班統計") { viewModel.openPage(StaffPage.STATS) }
        }
        Spacer(Modifier.height(16.dp))
        SettingsCard("學生") {
            PlaceholderButton("學生名單") { viewModel.openPage(StaffPage.STUDENTS) }
            PlaceholderButton("新增學生") { viewModel.beginAddStudent() }
        }
        Spacer(Modifier.height(16.dp))
        SettingsCard("匯入／匯出") {
            CsvImportMode.entries.forEach { mode ->
                OutlinedButton(onClick = { viewModel.setImportMode(mode) }, modifier = Modifier.fillMaxWidth()) {
                    Text(if (state.importMode == mode) "已選 ${mode.title}" else mode.title)
                }
            }
            PlaceholderButton("匯入學生名單") {
                viewModel.requestProtected(StaffProtectedAction.IMPORT, onPickRosterFile)
            }
            Text("選擇 Excel 或 CSV 檔", color = Color.Gray)
            Spacer(Modifier.height(12.dp))
            OutlinedTextField(
                state.googleSheetLink,
                viewModel::updateGoogleSheetLink,
                label = { Text("Google Sheet 連結") },
                modifier = Modifier.fillMaxWidth(),
                singleLine = true,
            )
            PlaceholderButton(if (state.importingRemote) "正在讀取 Google Sheet…" else "從 Google Sheet 匯入名單") {
                viewModel.requestProtected(StaffProtectedAction.IMPORT) { viewModel.importGoogleSheet() }
            }
            Text("請把試算表設為知道連結的人可檢視。欄位與 Excel／CSV 相同：學號、中文姓名、英文姓名、班別、卡號。", color = Color.Gray)
            Spacer(Modifier.height(12.dp))
            PlaceholderButton("匯入相片") {
                viewModel.requestProtected(StaffProtectedAction.IMPORT, onPickPhotoZip)
            }
            Text("選擇 ZIP，按相片檔名規則配對", color = Color.Gray)
            Spacer(Modifier.height(12.dp))
            OutlinedTextField(
                state.drivePhotoLink,
                viewModel::updateDrivePhotoLink,
                label = { Text("Google Drive 相片連結") },
                modifier = Modifier.fillMaxWidth(),
                singleLine = true,
            )
            PlaceholderButton(if (state.importingRemote) "正在讀取 Drive…" else "從 Google Drive 載入相片") {
                viewModel.requestProtected(StaffProtectedAction.IMPORT) { viewModel.importDrivePhotos() }
            }
            Text("可貼上公開相片、ZIP 或資料夾連結。私人檔案會顯示錯誤，請改為知道連結的人可檢視，或改用 ZIP。相片檔名要符合規則，例如 2026001.jpg。", color = Color.Gray)
            PlaceholderButton("匯出今日考勤") {
                viewModel.requestProtected(StaffProtectedAction.EXPORT) { viewModel.prepareExport(ExportKind.TODAY) }
            }
            PlaceholderButton("匯出學生名單") {
                viewModel.requestProtected(StaffProtectedAction.EXPORT) { viewModel.prepareExport(ExportKind.ROSTER) }
            }
            if (state.staffMessage != null) {
                Text(state.staffMessage, color = Color.Gray, modifier = Modifier.padding(top = 8.dp))
            }
        }
        Spacer(Modifier.height(16.dp))
        SettingsCard("一般設定") {
            OutlinedTextField(state.schoolName, viewModel::updateSchoolName, label = { Text("學校名稱") }, modifier = Modifier.fillMaxWidth(), singleLine = true)
            Spacer(Modifier.height(12.dp))
            OutlinedTextField(state.lateTime, viewModel::updateLateTime, label = { Text("遲到時間 HH:mm") }, modifier = Modifier.fillMaxWidth(), singleLine = true)
            Spacer(Modifier.height(12.dp))
            OutlinedTextField(state.photoRule, viewModel::updatePhotoRule, label = { Text("相片檔名規則") }, modifier = Modifier.fillMaxWidth(), singleLine = true)
            Text("可用 {學號} {班別} {中文姓名} {英文姓名} {卡號}", color = Color.Gray)
            Spacer(Modifier.height(12.dp))
            OutlinedTextField(state.deviceName, viewModel::updateDeviceName, label = { Text("裝置名稱") }, modifier = Modifier.fillMaxWidth(), singleLine = true)
            Spacer(Modifier.height(12.dp))
            Text("同步狀態：本機離線，未連接後台", color = Color.Gray)
            PlaceholderButton("密碼鎖定") { viewModel.openPage(StaffPage.SECURITY) }
        }
    }
}

@Composable
private fun StudentListScreen(state: AttendanceUiState, viewModel: AttendanceViewModel) {
    Column(Modifier.fillMaxSize().background(Color(0xFFEDF4FA)).padding(24.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Button(onClick = { viewModel.openPage(StaffPage.HOME) }) { Text("返回") }
            Spacer(Modifier.width(12.dp))
            Text("學生名單", fontSize = 28.sp, fontWeight = FontWeight.Bold, color = StaffInk)
            Spacer(Modifier.weight(1f))
            Button(onClick = viewModel::beginAddStudent) { Text("新增") }
        }
        OutlinedTextField(state.studentQuery, viewModel::setStudentQuery, label = { Text("搜尋") }, modifier = Modifier.fillMaxWidth())
        Spacer(Modifier.height(12.dp))
        Column(Modifier.verticalScroll(rememberScrollState())) {
            viewModel.filteredStudents().forEach { student ->
                OutlinedButton(onClick = { viewModel.beginEdit(student) }, modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
                    Text("${student.className} ${student.chineseName}  ${student.cardNumber}")
                }
            }
        }
    }
}

@Composable
private fun StudentEditorScreen(state: AttendanceUiState, viewModel: AttendanceViewModel) {
    val editor = state.editor ?: return
    var confirmDelete by remember { mutableStateOf(false) }
    if (confirmDelete) {
        AlertDialog(
            onDismissRequest = { confirmDelete = false },
            title = { Text("刪除學生") },
            text = { Text("會刪除 ${editor.chineseName}。歷史拍卡記錄會保留。") },
            confirmButton = {
                TextButton(onClick = {
                    confirmDelete = false
                    viewModel.requestProtected(StaffProtectedAction.DELETE) {
                        viewModel.deleteStudent(editor)
                        viewModel.openPage(StaffPage.STUDENTS)
                    }
                }) { Text("刪除") }
            },
            dismissButton = {
                TextButton(onClick = { confirmDelete = false }) { Text("取消") }
            },
        )
    }
    Column(Modifier.fillMaxSize().background(Color.White).padding(24.dp).verticalScroll(rememberScrollState())) {
        Row {
            Button(onClick = { viewModel.openPage(StaffPage.STUDENTS) }) { Text("取消") }
            Spacer(Modifier.width(12.dp))
            Button(onClick = viewModel::saveEditor) { Text("儲存") }
            Spacer(Modifier.width(12.dp))
            Button(onClick = { confirmDelete = true }) { Text("刪除") }
        }
        Spacer(Modifier.height(12.dp))
        OutlinedTextField(editor.chineseName, { value -> viewModel.updateEditor { it.copy(chineseName = value) } }, label = { Text("中文姓名") }, modifier = Modifier.fillMaxWidth())
        OutlinedTextField(editor.englishName, { value -> viewModel.updateEditor { it.copy(englishName = value) } }, label = { Text("英文姓名") }, modifier = Modifier.fillMaxWidth())
        OutlinedTextField(editor.className, { value -> viewModel.updateEditor { it.copy(className = value) } }, label = { Text("班別") }, modifier = Modifier.fillMaxWidth())
        OutlinedTextField(editor.studentNumber, { value -> viewModel.updateEditor { it.copy(studentNumber = value) } }, label = { Text("學號") }, modifier = Modifier.fillMaxWidth())
        OutlinedTextField(editor.cardNumber, { value -> viewModel.updateEditor { it.copy(cardNumber = value) } }, label = { Text("卡號") }, modifier = Modifier.fillMaxWidth())
        Button(onClick = viewModel::startBindingCard) { Text(if (state.bindingCard) "等待拍卡" else "拍新卡綁定") }
        if (state.staffMessage != null) Text(state.staffMessage, color = Color.Gray)
        if (state.editorError != null) Text(state.editorError, color = Color.Red)
        Text("預期相片檔名：${PhotoFileName.expectedName(state.photoRule, editor)}", color = Color.Gray)
    }
}

@Composable
private fun ImportPreviewScreen(state: AttendanceUiState, viewModel: AttendanceViewModel) {
    val preview = state.importPreview
    Column(Modifier.fillMaxSize().padding(24.dp).verticalScroll(rememberScrollState())) {
        Text("匯入預覽", fontSize = 28.sp, fontWeight = FontWeight.Bold)
        if (preview == null) {
            Text("沒有預覽")
        } else {
            Text("有效 ${preview.validRows.size}　錯誤 ${preview.errorRows.size}　${state.importMode.title}")
            preview.errorRows.forEach { row ->
                Text("第 ${row.lineNumber} 行 ${row.errors.joinToString("；")}", color = Color.Red)
            }
            preview.validRows.forEach { row ->
                Text("${row.className} ${row.chineseName} ${row.normalizedCard ?: row.rawCard}")
            }
            Button(onClick = viewModel::applyImport, enabled = preview.validRows.isNotEmpty()) { Text("匯入有效列") }
        }
        Button(onClick = { viewModel.openPage(StaffPage.HOME) }) { Text("返回") }
    }
}

@Composable
private fun ExportPreviewScreen(state: AttendanceUiState, viewModel: AttendanceViewModel) {
    Column(Modifier.fillMaxSize().padding(24.dp)) {
        Text(if (state.exportKind == ExportKind.TODAY) "匯出今日考勤" else "匯出學生名單", fontSize = 28.sp, fontWeight = FontWeight.Bold)
        Text(state.exportName, color = Color.Gray)
        Spacer(Modifier.height(12.dp))
        Text(state.exportText, modifier = Modifier.weight(1f).verticalScroll(rememberScrollState()))
        Button(onClick = { viewModel.openPage(StaffPage.HOME) }) { Text("返回") }
    }
}

@Composable
private fun SecurityScreen(state: AttendanceUiState, viewModel: AttendanceViewModel) {
    var current by remember { mutableStateOf("") }
    var newPin by remember { mutableStateOf("") }
    var confirm by remember { mutableStateOf("") }
    var message by remember { mutableStateOf<String?>(null) }
    Column(Modifier.fillMaxSize().padding(24.dp).verticalScroll(rememberScrollState())) {
        Text("密碼鎖定", fontSize = 28.sp, fontWeight = FontWeight.Bold)
        OutlinedTextField(current, { current = it }, label = { Text("目前 PIN") }, modifier = Modifier.fillMaxWidth())
        OutlinedTextField(newPin, { newPin = it }, label = { Text("新 PIN") }, modifier = Modifier.fillMaxWidth())
        OutlinedTextField(confirm, { confirm = it }, label = { Text("再輸入新 PIN") }, modifier = Modifier.fillMaxWidth())
        Button(onClick = { message = viewModel.changePin(current, newPin, confirm) ?: "PIN 已更新" }) { Text("儲存新 PIN") }
        if (message != null) Text(message!!)
        Spacer(Modifier.height(12.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            Button(onClick = { viewModel.updateIdleLock((state.idleLockSeconds - 30).coerceAtLeast(0)) }) { Text("-") }
            Text("閒置 ${state.idleLockSeconds} 秒後自動鎖", modifier = Modifier.padding(horizontal = 12.dp))
            Button(onClick = { viewModel.updateIdleLock(state.idleLockSeconds + 30) }) { Text("+") }
        }
        StaffProtectedAction.entries.forEach { action ->
            Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
                Text(action.title, modifier = Modifier.weight(1f))
                Switch(checked = state.pinFlags[action] != false, onCheckedChange = { viewModel.setRequiresPin(action, it) })
            }
        }
        Button(onClick = { viewModel.openPage(StaffPage.HOME) }) { Text("返回") }
    }
}

@Composable
private fun SettingsCard(title: String, content: @Composable () -> Unit) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(16.dp))
            .background(Color.White)
            .padding(20.dp),
    ) {
        Text(title, fontSize = 22.sp, fontWeight = FontWeight.SemiBold, color = StaffInk)
        Spacer(Modifier.height(12.dp))
        content()
    }
}

@Composable
private fun StatLine(label: String, value: String) {
    Row(modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
        Text(label, fontSize = 18.sp, color = Color.DarkGray)
        Spacer(Modifier.weight(1f))
        Text(value, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = StaffInk)
    }
}

@Composable
private fun PlaceholderButton(label: String, onClick: () -> Unit) {
    OutlinedButton(onClick = onClick, modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
        Text(label)
    }
}

@Composable
internal fun ClassStatisticsScreen(
    viewModel: AttendanceViewModel,
    showBackButton: Boolean = true,
) {
    val stats = viewModel.classStatistics()
    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(Color(0xFFEDF4FA))
            .padding(24.dp)
            .verticalScroll(rememberScrollState()),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            if (showBackButton) {
                Button(onClick = { viewModel.openPage(StaffPage.HOME) }) { Text("返回") }
                Spacer(Modifier.width(12.dp))
            }
            Text("今日統計", fontSize = 28.sp, fontWeight = FontWeight.Bold, color = StaffInk)
        }
        Spacer(Modifier.height(16.dp))
        stats.grades.forEach { grade ->
            Text(grade.title, fontSize = 18.sp, fontWeight = FontWeight.Bold, color = StaffInk)
            Spacer(Modifier.height(8.dp))
            grade.classes.chunked(4).forEach { rowItems ->
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    rowItems.forEach { item ->
                        Column(
                            modifier = Modifier
                                .weight(1f)
                                .clip(RoundedCornerShape(12.dp))
                                .background(Color.White)
                                .padding(10.dp),
                        ) {
                            Row(Modifier.fillMaxWidth()) {
                                Text(item.className, fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = StaffInk)
                                Spacer(Modifier.weight(1f))
                                Text("${item.total}", color = Color.Gray, fontSize = 12.sp)
                            }
                            Spacer(Modifier.height(4.dp))
                            Row(Modifier.fillMaxWidth()) {
                                Text("到 ${item.present}", color = Color(0xFF2A8C52), fontWeight = FontWeight.Bold, fontSize = 14.sp)
                                Spacer(Modifier.weight(1f))
                                Text("未 ${item.absent}", color = Color(0xFFC0473D), fontWeight = FontWeight.Bold, fontSize = 14.sp)
                            }
                        }
                    }
                    repeat(4 - rowItems.size) {
                        Spacer(Modifier.weight(1f))
                    }
                }
                Spacer(Modifier.height(8.dp))
            }
            Spacer(Modifier.height(8.dp))
        }
        Text("全校", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = StaffInk)
        Spacer(Modifier.height(8.dp))
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            SchoolTotalTile("到校", stats.present, Color(0xFF2A8C52), Modifier.weight(1f))
            SchoolTotalTile("未到", stats.absent, Color(0xFFC0473D), Modifier.weight(1f))
            SchoolTotalTile("全校", stats.total, StaffInk, Modifier.weight(1f))
        }
    }
}

@Composable
private fun SchoolTotalTile(title: String, value: Int, color: Color, modifier: Modifier = Modifier) {
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(16.dp))
            .background(color)
            .padding(16.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(title, color = Color.White, fontSize = 16.sp)
        Text("$value", color = Color.White, fontSize = 32.sp, fontWeight = FontWeight.Bold)
    }
}
