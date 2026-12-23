package com.rockfu.studentattend

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.rememberCoroutineScope
import kotlinx.coroutines.launch
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Sensors
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.abs

private val IdleBackground = Color(0xFFEDF4FA)
private val DuplicateBackground = Color(0xFFFAE673)
private val UnknownBackground = Color(0xFFB8292E)
private val SuccessGreen = Color(0xFF2E9E52)
private val DuplicateGold = Color(0xFFDBA314)
private val Ink = Color(0xFF1F2E47)

@OptIn(ExperimentalFoundationApi::class)
@Composable
fun AttendanceScreen(
    state: AttendanceUiState,
    onTestCardNumberChange: (String) -> Unit,
    onTestFieldFocusChanged: (Boolean) -> Unit,
    onSubmitTestField: () -> Unit,
    onOpenStaffSettings: () -> Unit,
    viewModel: AttendanceViewModel,
) {
    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }
    val pagerState = rememberPagerState(pageCount = { 2 })
    val scope = rememberCoroutineScope()
    LaunchedEffect(Unit) {
        while (true) {
            now = System.currentTimeMillis()
            delay(1_000)
        }
    }
    LaunchedEffect(state.display) {
        if (state.display != AttendanceDisplay.Idle && pagerState.currentPage != 0) {
            pagerState.animateScrollToPage(0)
        }
    }

    HorizontalPager(
        state = pagerState,
        modifier = Modifier.fillMaxSize(),
    ) { page ->
        if (page == 0) {
            TapPage(
                state = state,
                nowMillis = now,
                onTestCardNumberChange = onTestCardNumberChange,
                onTestFieldFocusChanged = onTestFieldFocusChanged,
                onSubmitTestField = {
                    scope.launch { pagerState.animateScrollToPage(0) }
                    onSubmitTestField()
                },
                onOpenStaffSettings = onOpenStaffSettings,
            )
        } else {
            ClassStatisticsScreen(viewModel = viewModel, showBackButton = false)
        }
    }
}

@Composable
private fun TapPage(
    state: AttendanceUiState,
    nowMillis: Long,
    onTestCardNumberChange: (String) -> Unit,
    onTestFieldFocusChanged: (Boolean) -> Unit,
    onSubmitTestField: () -> Unit,
    onOpenStaffSettings: () -> Unit,
) {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(backgroundFor(state.display))
            .padding(horizontal = 24.dp, vertical = 16.dp)
    ) {
        Column(modifier = Modifier.fillMaxSize()) {
            Header(schoolName = state.schoolName, nowMillis = nowMillis, onOpenStaffSettings = onOpenStaffSettings)
            Spacer(Modifier.height(12.dp))
            Box(
                modifier = Modifier
                    .weight(1f)
                    .fillMaxWidth(),
                contentAlignment = Alignment.Center,
            ) {
                when (val display = state.display) {
                    AttendanceDisplay.Idle -> IdlePrompt()
                    is AttendanceDisplay.Success -> StudentResult(
                        student = display.student,
                        caption = "簽到成功",
                        border = SuccessGreen,
                        captionColor = Color.White,
                    )
                    is AttendanceDisplay.Duplicate -> StudentResult(
                        student = display.student,
                        caption = "已簽到  ${formatTime(display.firstTappedAtMillis)}",
                        border = DuplicateGold,
                        captionColor = Color(0xFF594006),
                    )
                    is AttendanceDisplay.Unknown -> UnknownResult("未登記卡", display.cardNumber)
                    is AttendanceDisplay.Invalid -> UnknownResult("未能讀取", display.message)
                }
            }
            TestEntryBar(
                value = state.testCardNumber,
                onValueChange = onTestCardNumberChange,
                onFocusChanged = onTestFieldFocusChanged,
                onSubmit = onSubmitTestField,
            )
            Spacer(Modifier.height(12.dp))
            StatsBar(arrived = state.arrivedCount, roster = state.rosterCount)
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun Header(schoolName: String, nowMillis: Long, onOpenStaffSettings: () -> Unit) {
    Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(
            schoolName,
            color = Color.Gray,
            fontSize = 20.sp,
            fontWeight = FontWeight.SemiBold,
            modifier = Modifier.combinedClickable(
                onClick = {},
                onLongClick = onOpenStaffSettings,
            ),
        )
        Spacer(Modifier.weight(1f))
        Column(horizontalAlignment = Alignment.End) {
            Text(formatDate(nowMillis), color = Color.Gray, fontSize = 18.sp, fontWeight = FontWeight.SemiBold)
            Text(formatTime(nowMillis), color = Color.Gray, fontSize = 22.sp, fontWeight = FontWeight.SemiBold)
        }
    }
}

@Composable
private fun IdlePrompt() {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Icon(
            imageVector = Icons.Filled.Sensors,
            contentDescription = null,
            tint = Color(0xFF296BB3),
            modifier = Modifier.size(88.dp),
        )
        Text("請拍卡", fontSize = 64.sp, fontWeight = FontWeight.Bold, color = Ink)
        Spacer(Modifier.height(8.dp))
        Text("將學生證靠近讀卡器", fontSize = 22.sp, color = Color.Gray)
    }
}

@Composable
private fun StudentResult(
    student: Student,
    caption: String,
    border: Color,
    captionColor: Color,
) {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        StudentPhotoPlaceholder(student = student, border = border)
        Spacer(Modifier.height(16.dp))
        Text(student.className, fontSize = 32.sp, fontWeight = FontWeight.SemiBold, color = Color.Gray)
        Text(
            student.chineseName,
            fontSize = 56.sp,
            fontWeight = FontWeight.Bold,
            color = Ink,
            textAlign = TextAlign.Center,
        )
        Text(student.englishName, fontSize = 28.sp, color = Color.Gray)
        Spacer(Modifier.height(10.dp))
        Text(
            caption,
            color = captionColor,
            fontSize = 20.sp,
            fontWeight = FontWeight.SemiBold,
            modifier = Modifier
                .clip(RoundedCornerShape(50))
                .background(border)
                .padding(horizontal = 16.dp, vertical = 8.dp),
        )
    }
}

@Composable
private fun StudentPhotoPlaceholder(student: Student, border: Color) {
    val colors = listOf(
        Color(0xFF2E6BB8),
        Color(0xFF298575),
        Color(0xFF8C529E),
        Color(0xFFB86138),
        Color(0xFF475C94),
    )
    val color = colors[abs(student.id.hashCode()) % colors.size]
    Box(
        modifier = Modifier
            .size(240.dp)
            .clip(RoundedCornerShape(28.dp))
            .background(Brush.linearGradient(listOf(color, color.copy(alpha = 0.82f))))
            .border(10.dp, border, RoundedCornerShape(28.dp)),
        contentAlignment = Alignment.Center,
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Icon(
                imageVector = Icons.Filled.Person,
                contentDescription = "學生相片預留位置",
                tint = Color.White,
                modifier = Modifier.size(96.dp),
            )
            Text(initials(student), color = Color.White, fontSize = 28.sp, fontWeight = FontWeight.SemiBold)
        }
    }
}

@Composable
private fun UnknownResult(title: String, detail: String) {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Icon(Icons.Filled.Warning, contentDescription = null, tint = Color.White, modifier = Modifier.size(84.dp))
        Text(title, color = Color.White, fontSize = 48.sp, fontWeight = FontWeight.Bold)
        Spacer(Modifier.height(8.dp))
        Text(detail, color = Color.White, fontSize = 32.sp, fontFamily = FontFamily.Monospace)
    }
}

@Composable
private fun TestEntryBar(
    value: String,
    onValueChange: (String) -> Unit,
    onFocusChanged: (Boolean) -> Unit,
    onSubmit: () -> Unit,
) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Text("測試卡號", fontWeight = FontWeight.SemiBold, color = Color.DarkGray)
        OutlinedTextField(
            value = value,
            onValueChange = onValueChange,
            modifier = Modifier
                .weight(1f)
                .onFocusChanged { onFocusChanged(it.isFocused) },
            singleLine = true,
            placeholder = { Text("輸入 EM 卡號") },
            keyboardOptions = KeyboardOptions(
                keyboardType = KeyboardType.Number,
                imeAction = ImeAction.Done,
            ),
            keyboardActions = KeyboardActions(onDone = { onSubmit() }),
        )
        Button(onClick = onSubmit, enabled = value.isNotBlank()) {
            Text("送出")
        }
    }
}

@Composable
private fun StatsBar(arrived: Int, roster: Int) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(16.dp))
            .background(Ink)
            .padding(horizontal = 24.dp, vertical = 16.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text("今日到校", color = Color.White, fontSize = 32.sp, fontWeight = FontWeight.SemiBold)
        Spacer(Modifier.weight(1f))
        Text("$arrived / $roster", color = Color.White, fontSize = 56.sp, fontWeight = FontWeight.Bold)
    }
}

private fun backgroundFor(display: AttendanceDisplay): Color = when (display) {
    AttendanceDisplay.Idle, is AttendanceDisplay.Success -> IdleBackground
    is AttendanceDisplay.Duplicate -> DuplicateBackground
    is AttendanceDisplay.Unknown, is AttendanceDisplay.Invalid -> UnknownBackground
}

private fun initials(student: Student): String {
    val letters = student.englishName.split(" ").mapNotNull { it.firstOrNull() }.take(2)
    return if (letters.isEmpty()) student.chineseName.take(1) else letters.joinToString("")
}

private fun formatDate(millis: Long): String {
    return SimpleDateFormat("yyyy年M月d日 EEEE", Locale.TRADITIONAL_CHINESE).format(Date(millis))
}

private fun formatTime(millis: Long): String {
    return SimpleDateFormat("HH:mm:ss", Locale.getDefault()).format(Date(millis))
}
