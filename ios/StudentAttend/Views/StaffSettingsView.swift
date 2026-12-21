import SwiftUI

struct StaffSettingsView: View {
    @ObservedObject var viewModel: AttendanceViewModel
    @State private var schoolNameDraft = ""
    @State private var lateTimeDraft = Date()
    @State private var placeholderMessage: String?

    var body: some View {
        NavigationStack {
            List {
                Section("今日統計") {
                    LabeledContent("今日到校", value: "\(viewModel.arrivedCount)")
                    LabeledContent("全校人數", value: "\(viewModel.rosterCount)")
                    LabeledContent("未到", value: "\(max(viewModel.rosterCount - viewModel.arrivedCount, 0))")
                    LabeledContent("出席率", value: attendanceRate)
                }

                Section("匯入／匯出") {
                    Button("匯入學生名單") { placeholderMessage = "匯入學生名單稍後提供，這一版只保留入口。" }
                    Button("匯入相片") { placeholderMessage = "匯入相片稍後提供，這一版只保留入口。" }
                    Button("匯出今日考勤") { placeholderMessage = "匯出今日考勤稍後提供，這一版只保留入口。" }
                    Button("匯出學生名單") { placeholderMessage = "匯出學生名單稍後提供，這一版只保留入口。" }
                }

                Section("一般設定") {
                    TextField("學校名稱", text: $schoolNameDraft)
                        .accessibilityIdentifier("settings-school-name")
                    DatePicker("遲到時間", selection: $lateTimeDraft, displayedComponents: .hourAndMinute)
                        .accessibilityIdentifier("settings-late-time")
                    LabeledContent("職員 PIN", value: "預設 1234")
                }
            }
            .navigationTitle("職員設定")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("離開") {
                        save()
                        viewModel.lockStaffSettings()
                    }
                    .accessibilityIdentifier("settings-leave")
                }
            }
            .onAppear {
                schoolNameDraft = viewModel.schoolName
                lateTimeDraft = Self.date(from: viewModel.lateTime)
            }
            .onDisappear {
                save()
            }
            .alert("稍後提供", isPresented: Binding(
                get: { placeholderMessage != nil },
                set: { if !$0 { placeholderMessage = nil } }
            )) {
                Button("知道了", role: .cancel) { placeholderMessage = nil }
            } message: {
                Text(placeholderMessage ?? "")
            }
        }
    }

    private var attendanceRate: String {
        guard viewModel.rosterCount > 0 else { return "0%" }
        let rate = Double(viewModel.arrivedCount) / Double(viewModel.rosterCount) * 100
        return String(format: "%.0f%%", rate)
    }

    private func save() {
        viewModel.updateSchoolName(schoolNameDraft)
        viewModel.updateLateTime(Self.timeString(from: lateTimeDraft))
    }

    private static func date(from time: String) -> Date {
        let parts = time.split(separator: ":")
        var components = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        components.hour = Int(parts.first ?? "8")
        components.minute = Int(parts.dropFirst().first ?? "15")
        return Calendar.current.date(from: components) ?? Date()
    }

    private static func timeString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}
