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
import androidx.compose.material3.Button
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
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
    onSchoolNameChange: (String) -> Unit,
    onLateTimeChange: (String) -> Unit,
    onLeave: () -> Unit,
) {
    var placeholder by remember { mutableStateOf<String?>(null) }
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
            Button(onClick = onLeave) { Text("離開") }
        }
        Spacer(Modifier.height(20.dp))
        SettingsCard("今日統計") {
            StatLine("今日到校", "${state.arrivedCount}")
            StatLine("全校人數", "${state.rosterCount}")
            StatLine("未到", "${(state.rosterCount - state.arrivedCount).coerceAtLeast(0)}")
            StatLine("出席率", attendanceRate(state.arrivedCount, state.rosterCount))
        }
        Spacer(Modifier.height(16.dp))
        SettingsCard("匯入／匯出") {
            PlaceholderButton("匯入學生名單") { placeholder = "匯入學生名單稍後提供，這一版只保留入口。" }
            PlaceholderButton("匯入相片") { placeholder = "匯入相片稍後提供，這一版只保留入口。" }
            PlaceholderButton("匯出今日考勤") { placeholder = "匯出今日考勤稍後提供，這一版只保留入口。" }
            PlaceholderButton("匯出學生名單") { placeholder = "匯出學生名單稍後提供，這一版只保留入口。" }
            if (placeholder != null) {
                Text(placeholder!!, color = Color.Gray, modifier = Modifier.padding(top = 8.dp))
            }
        }
        Spacer(Modifier.height(16.dp))
        SettingsCard("一般設定") {
            OutlinedTextField(
                value = state.schoolName,
                onValueChange = onSchoolNameChange,
                label = { Text("學校名稱") },
                modifier = Modifier.fillMaxWidth(),
                singleLine = true,
            )
            Spacer(Modifier.height(12.dp))
            OutlinedTextField(
                value = state.lateTime,
                onValueChange = onLateTimeChange,
                label = { Text("遲到時間 HH:mm") },
                modifier = Modifier.fillMaxWidth(),
                singleLine = true,
            )
            Spacer(Modifier.height(12.dp))
            Text("職員 PIN 預設 1234", color = Color.Gray)
        }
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

private fun attendanceRate(arrived: Int, roster: Int): String {
    if (roster <= 0) return "0%"
    return "${(arrived * 100) / roster}%"
}
