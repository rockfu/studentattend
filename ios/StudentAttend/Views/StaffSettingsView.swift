import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct StaffSettingsView: View {
    @ObservedObject var viewModel: AttendanceViewModel
    @State private var schoolNameDraft = ""
    @State private var lateTimeDraft = Date()
    @State private var photoRuleDraft = ""
    @State private var deviceNameDraft = ""
    @State private var drivePhotoLinkDraft = ""
    @State private var googleSheetLinkDraft = ""
    @State private var showImporter = false
    @State private var showPhotoImporter = false
    @State private var importMode: CsvImportMode = .upsert
    @State private var csvPreview: CsvPreview?
    @State private var photoImportSummary: String?
    @State private var importError: String?

    var body: some View {
        NavigationStack {
            List {
                Section("今日統計") {
                    NavigationLink("查看各班統計") {
                        ClassStatisticsView(viewModel: viewModel)
                    }
                    .accessibilityIdentifier("settings-class-stats")
                }

                Section("學生") {
                    NavigationLink("學生名單") {
                        StudentListView(viewModel: viewModel)
                    }
                    .accessibilityIdentifier("settings-student-list")
                    NavigationLink("新增學生") {
                        StudentListView(viewModel: viewModel, startAdding: true)
                    }
                }

                Section("匯入／匯出") {
                    Picker("匯入模式", selection: $importMode) {
                        ForEach(CsvImportMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    Button("匯入學生名單") {
                        viewModel.requestProtectedAction(.importData) { showImporter = true }
                    }
                    .accessibilityIdentifier("settings-import-csv")
                    Text("選擇 Excel 或 CSV 檔")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    TextField("Google Sheet 連結", text: $googleSheetLinkDraft)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .accessibilityIdentifier("settings-sheet-link")
                    Button("貼上 Sheet 連結") {
                        pasteIntoSheetLink()
                    }
                    .accessibilityIdentifier("settings-paste-sheet")
                    Button(viewModel.isImportingGoogleSheet ? "正在讀取 Google Sheet…" : "從 Google Sheet 匯入名單") {
                        viewModel.requestProtectedAction(.importData) {
                            viewModel.updateGoogleSheetLink(googleSheetLinkDraft)
                            Task { await importGoogleSheet() }
                        }
                    }
                    .disabled(viewModel.isImportingGoogleSheet)
                    .accessibilityIdentifier("settings-import-sheet")
                    Text("請把試算表設為知道連結的人可檢視。欄位與 Excel／CSV 相同：學號、中文姓名、英文姓名、班別、卡號。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("匯入相片") {
                        viewModel.requestProtectedAction(.importData) {
                            viewModel.updatePhotoRule(photoRuleDraft)
                            showPhotoImporter = true
                        }
                    }
                    .accessibilityIdentifier("settings-import-photos")
                    Text("選擇 ZIP，按相片檔名規則配對")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    TextField("Google Drive 相片連結", text: $drivePhotoLinkDraft)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .accessibilityIdentifier("settings-drive-link")
                    Button("貼上 Drive 連結") {
                        pasteIntoDriveLink()
                    }
                    .accessibilityIdentifier("settings-paste-drive")
                    Button(viewModel.isImportingDrivePhotos ? "正在讀取 Drive…" : "從 Google Drive 載入相片") {
                        viewModel.requestProtectedAction(.importData) {
                            viewModel.updatePhotoRule(photoRuleDraft)
                            viewModel.updateDrivePhotoLink(drivePhotoLinkDraft)
                            Task {
                                photoImportSummary = await viewModel.importDrivePhotos()
                            }
                        }
                    }
                    .disabled(viewModel.isImportingDrivePhotos)
                    .accessibilityIdentifier("settings-import-drive")
                    Text("可貼上公開相片、ZIP 或資料夾連結。私人檔案會顯示錯誤，請改為知道連結的人可檢視，或改用 ZIP。相片檔名要符合規則，例如 2026001.jpg。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    NavigationLink("匯出今日考勤") {
                        ExportPreviewView(viewModel: viewModel, kind: .today)
                    }
                    .accessibilityIdentifier("settings-export-today")
                    NavigationLink("匯出學生名單") {
                        ExportPreviewView(viewModel: viewModel, kind: .roster)
                    }
                    .accessibilityIdentifier("settings-export-roster")
                }

                Section("一般設定") {
                    TextField("學校名稱", text: $schoolNameDraft)
                        .accessibilityIdentifier("settings-school-name")
                    DatePicker("遲到時間", selection: $lateTimeDraft, displayedComponents: .hourAndMinute)
                    TextField("相片檔名規則", text: $photoRuleDraft)
                    Text("可用 {學號} {班別} {中文姓名} {英文姓名} {卡號}")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    TextField("裝置名稱", text: $deviceNameDraft)
                    LabeledContent("同步狀態", value: "本機離線，未連接後台")
                }

                Section("密碼鎖定") {
                    NavigationLink("更改職員 PIN") {
                        ChangePinView(viewModel: viewModel)
                    }
                    Stepper("閒置 \(viewModel.idleLockSeconds) 秒後自動鎖", value: Binding(
                        get: { viewModel.idleLockSeconds },
                        set: { viewModel.updateIdleLockSeconds($0) }
                    ), in: 0...600, step: 30)
                    ForEach(StaffProtectedAction.allCases) { action in
                        Toggle(action.title, isOn: Binding(
                            get: { viewModel.requiresPin(for: action) },
                            set: { viewModel.setRequiresPin($0, for: action) }
                        ))
                    }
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
                photoRuleDraft = viewModel.photoRule
                deviceNameDraft = viewModel.deviceName
                drivePhotoLinkDraft = viewModel.drivePhotoLink
                googleSheetLinkDraft = viewModel.googleSheetLink
                viewModel.bumpStaffActivity()
            }
            .onDisappear { save() }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: SpreadsheetImport.rosterTypes) { result in
            switch result {
            case .success(let url):
                loadSpreadsheet(url)
            case .failure:
                importError = "未能開啟檔案選擇"
            }
        }
        .fileImporter(isPresented: $showPhotoImporter, allowedContentTypes: SpreadsheetImport.zipTypes) { result in
            switch result {
            case .success(let url):
                importPhotoZip(url)
            case .failure:
                importError = "未能開啟 ZIP 選擇"
            }
        }
        .sheet(isPresented: Binding(
            get: { csvPreview != nil },
            set: { if !$0 { csvPreview = nil } }
        )) {
            if let csvPreview {
                CsvImportPreviewView(viewModel: viewModel, preview: csvPreview, mode: importMode) {
                    self.csvPreview = nil
                }
            }
        }
        .sheet(isPresented: Binding(
            get: { viewModel.pendingProtectedAction != nil },
            set: { if !$0 { viewModel.cancelActionPin() } }
        )) {
            ActionPinSheet(viewModel: viewModel)
        }
        .alert("相片匯入", isPresented: Binding(
            get: { photoImportSummary != nil },
            set: { if !$0 { photoImportSummary = nil } }
        )) {
            Button("知道了", role: .cancel) { photoImportSummary = nil }
        } message: {
            Text(photoImportSummary ?? "")
        }
        .alert("匯入", isPresented: Binding(
            get: { importError != nil },
            set: { if !$0 { importError = nil } }
        )) {
            Button("知道了", role: .cancel) { importError = nil }
        } message: {
            Text(importError ?? "")
        }
    }

    private func save() {
        viewModel.updateSchoolName(schoolNameDraft)
        viewModel.updateLateTime(Self.timeString(from: lateTimeDraft))
        viewModel.updatePhotoRule(photoRuleDraft)
        viewModel.updateDeviceName(deviceNameDraft)
        viewModel.updateDrivePhotoLink(drivePhotoLinkDraft)
        viewModel.updateGoogleSheetLink(googleSheetLinkDraft)
    }

    private func pasteIntoSheetLink() {
        if let text = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
            googleSheetLinkDraft = text
        } else {
            importError = "剪貼簿沒有連結"
        }
    }

    private func pasteIntoDriveLink() {
        if let text = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
            drivePhotoLinkDraft = text
        } else {
            importError = "剪貼簿沒有連結"
        }
    }

    private func importGoogleSheet() async {
        do {
            csvPreview = try await viewModel.previewGoogleSheet(mode: importMode)
        } catch {
            importError = error.localizedDescription
        }
    }

    private func loadSpreadsheet(_ url: URL) {
        do {
            csvPreview = try viewModel.previewSpreadsheet(at: url, mode: importMode)
        } catch {
            importError = error.localizedDescription
        }
    }

    private func importPhotoZip(_ url: URL) {
        do {
            let result = try viewModel.importPhotoZip(at: url)
            if result.matched == 0 && result.unmatched.isEmpty {
                photoImportSummary = "ZIP 入面沒有相片。"
            } else if result.unmatched.isEmpty {
                photoImportSummary = "已配對 \(result.matched) 張相片。"
            } else {
                photoImportSummary = "已配對 \(result.matched) 張。未配對：\(result.unmatched.joined(separator: "、"))"
            }
        } catch {
            importError = "未能讀取 ZIP"
        }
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

struct StudentListView: View {
    @ObservedObject var viewModel: AttendanceViewModel
    var startAdding: Bool = false
    @State private var query = ""
    @State private var editorStudent: Student?
    @State private var pendingDelete: Student?
    @State private var didStartAdding = false

    var body: some View {
        List {
            ForEach(viewModel.filteredStudents(query: query)) { student in
                Button {
                    viewModel.requestProtectedAction(.editStudent) {
                        editorStudent = student
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(student.className)  \(student.chineseName)")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Text("\(student.englishName)  \(student.studentNumber)  \(student.cardNumber)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("student-row-\(student.studentNumber)")
                .swipeActions {
                    Button("刪除", role: .destructive) {
                        pendingDelete = student
                    }
                }
            }
        }
        .navigationTitle("學生名單")
        .searchable(text: $query, prompt: "搜尋姓名、班別、學號或卡號")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("新增") {
                    viewModel.requestProtectedAction(.editStudent) {
                        editorStudent = Student(
                            id: UUID().uuidString,
                            studentNumber: "",
                            chineseName: "",
                            englishName: "",
                            className: "",
                            cardNumber: ""
                        )
                    }
                }
                .accessibilityIdentifier("student-add")
            }
        }
        .sheet(item: $editorStudent) { student in
            StudentEditorView(viewModel: viewModel, student: student)
        }
        .alert("刪除學生", isPresented: Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        )) {
            Button("取消", role: .cancel) { pendingDelete = nil }
            Button("刪除", role: .destructive) {
                if let pendingDelete {
                    viewModel.requestProtectedAction(.deleteStudent) {
                        viewModel.deleteStudent(pendingDelete)
                    }
                }
                pendingDelete = nil
            }
        } message: {
            Text("會刪除 \(pendingDelete?.chineseName ?? "") 同相片。歷史拍卡記錄會保留。")
        }
        .onAppear {
            viewModel.bumpStaffActivity()
            if startAdding && !didStartAdding {
                didStartAdding = true
                viewModel.requestProtectedAction(.editStudent) {
                    editorStudent = Student(
                        id: UUID().uuidString,
                        studentNumber: "",
                        chineseName: "",
                        englishName: "",
                        className: "",
                        cardNumber: ""
                    )
                }
            }
        }
    }
}

struct StudentEditorView: View {
    @ObservedObject var viewModel: AttendanceViewModel
    @State var student: Student
    @State private var errorMessage: String?
    @State private var showPhotoPicker = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                TextField("中文姓名", text: $student.chineseName)
                TextField("英文姓名", text: $student.englishName)
                TextField("班別", text: $student.className)
                TextField("學號", text: $student.studentNumber)
                TextField("卡號", text: $student.cardNumber)
                    .keyboardType(.numberPad)
                    .accessibilityIdentifier("student-card-field")
                Button(viewModel.bindingCard ? "等待拍卡…" : "拍新卡綁定") {
                    viewModel.startBindingCard()
                }
                if viewModel.bindingCard {
                    TextField("輸入新卡號後儲存，或直接拍卡", text: $viewModel.boundCardNumber)
                        .keyboardType(.numberPad)
                }
                if !viewModel.boundCardNumber.isEmpty {
                    Text("已綁定 \(viewModel.boundCardNumber)")
                }
                Button("選擇相片") { showPhotoPicker = true }
                if let image = viewModel.photoImage(for: student) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 180)
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            .navigationTitle(student.chineseName.isEmpty ? "新增學生" : "編輯學生")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        viewModel.stopBindingCard()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("儲存") { save() }
                }
            }
            .onChange(of: viewModel.boundCardNumber) { _, newValue in
                if !newValue.isEmpty {
                    student.cardNumber = newValue
                    viewModel.stopBindingCard()
                }
            }
            .fileImporter(isPresented: $showPhotoPicker, allowedContentTypes: [.image]) { result in
                if case .success(let url) = result {
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    if let data = try? Data(contentsOf: url) {
                        if student.chineseName.isEmpty {
                            errorMessage = "請先儲存學生，再換相"
                        } else {
                            if viewModel.students.contains(where: { $0.id == student.id }) == false {
                                _ = viewModel.saveStudent(student)
                            }
                            viewModel.saveStudentPhoto(studentId: student.id, data: data)
                            student.photoFileName = "\(student.id).jpg"
                        }
                    }
                }
            }
        }
    }

    private func save() {
        if !viewModel.boundCardNumber.isEmpty {
            student.cardNumber = viewModel.boundCardNumber
        }
        if let error = viewModel.saveStudent(student) {
            errorMessage = error
        } else {
            viewModel.stopBindingCard()
            dismiss()
        }
    }
}

struct CsvImportPreviewView: View {
    @ObservedObject var viewModel: AttendanceViewModel
    let preview: CsvPreview
    let mode: CsvImportMode
    var onClose: () -> Void

    var body: some View {
        NavigationStack {
            List {
                Section("預覽") {
                    LabeledContent("有效", value: "\(preview.validRows.count)")
                    LabeledContent("錯誤", value: "\(preview.errorRows.count)")
                    LabeledContent("模式", value: mode.title)
                }
                if !preview.errorRows.isEmpty {
                    Section("錯誤列") {
                        ForEach(preview.errorRows) { row in
                            VStack(alignment: .leading) {
                                Text("第 \(row.lineNumber) 行  \(row.studentNumber)  \(row.chineseName)")
                                Text(row.errors.joined(separator: "；"))
                                    .foregroundStyle(.red)
                            }
                        }
                    }
                }
                Section("有效列") {
                    ForEach(preview.validRows) { row in
                        Text("\(row.className)  \(row.chineseName)  \(row.normalizedCard ?? row.rawCard)")
                    }
                }
            }
            .navigationTitle("匯入預覽")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消", action: onClose)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("匯入有效列") {
                        viewModel.applyCSV(preview, mode: mode)
                        onClose()
                    }
                    .disabled(preview.validRows.isEmpty)
                    .accessibilityIdentifier("csv-apply")
                }
            }
        }
    }
}

enum ExportKind {
    case today
    case roster
}

struct ExportPreviewView: View {
    @ObservedObject var viewModel: AttendanceViewModel
    let kind: ExportKind
    @State private var exportURL: URL?
    @State private var unlocked = false

    var body: some View {
        Group {
            if unlocked || !viewModel.requiresPin(for: .exportData) {
                let payload = kind == .today ? viewModel.exportTodayCSV() : viewModel.exportRosterCSV()
                VStack(alignment: .leading, spacing: 16) {
                    Text(payload.name)
                        .font(.headline)
                    ScrollView {
                        Text(payload.text)
                            .font(.system(.body, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Button("分享 CSV") {
                        let url = FileManager.default.temporaryDirectory.appendingPathComponent(payload.name)
                        try? payload.text.data(using: .utf8)?.write(to: url)
                        exportURL = url
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("export-share")
                }
                .padding()
            } else {
                Text("匯出前請再輸入職員 PIN")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle(kind == .today ? "匯出今日考勤" : "匯出學生名單")
        .onAppear {
            viewModel.bumpStaffActivity()
            if !unlocked {
                viewModel.requestProtectedAction(.exportData) { unlocked = true }
            }
        }
        .sheet(isPresented: Binding(
            get: { exportURL != nil },
            set: { if !$0 { exportURL = nil } }
        )) {
            if let exportURL {
                ShareSheet(url: exportURL)
            }
        }
        .accessibilityIdentifier("export-preview")
    }
}

struct ChangePinView: View {
    @ObservedObject var viewModel: AttendanceViewModel
    @State private var current = ""
    @State private var newPin = ""
    @State private var confirm = ""
    @State private var message: String?

    var body: some View {
        Form {
            SecureField("目前 PIN", text: $current)
                .keyboardType(.numberPad)
            SecureField("新 PIN", text: $newPin)
                .keyboardType(.numberPad)
            SecureField("再輸入新 PIN", text: $confirm)
                .keyboardType(.numberPad)
            Button("儲存新 PIN") {
                message = viewModel.changePin(current: current, newPin: newPin, confirm: confirm) ?? "PIN 已更新"
            }
            if let message {
                Text(message)
            }
        }
        .navigationTitle("更改職員 PIN")
    }
}

struct ActionPinSheet: View {
    @ObservedObject var viewModel: AttendanceViewModel

    var body: some View {
        StaffPinView(
            pin: $viewModel.actionPinInput,
            errorMessage: viewModel.actionPinError,
            onSubmit: viewModel.submitActionPin,
            onCancel: viewModel.cancelActionPin
        )
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct ClassStatisticsView: View {
    @ObservedObject var viewModel: AttendanceViewModel
    var tracksStaffActivity = true

    var body: some View {
        let stats = viewModel.classStatistics()
        GeometryReader { proxy in
            let columns = proxy.size.width >= 1100 ? 5 : 4
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(stats.grades) { grade in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(grade.title)
                                .font(.subheadline.weight(.bold))
                            LazyVGrid(
                                columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns),
                                spacing: 8
                            ) {
                                ForEach(grade.classes) { item in
                                    ClassStatCard(stat: item)
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("全校")
                            .font(.subheadline.weight(.bold))
                        HStack(spacing: 8) {
                            StatTile(title: "到校", value: stats.present, color: Color(red: 0.16, green: 0.55, blue: 0.32))
                            StatTile(title: "未到", value: stats.absent, color: Color(red: 0.75, green: 0.28, blue: 0.24))
                            StatTile(title: "全校", value: stats.total, color: Color(red: 0.12, green: 0.18, blue: 0.28))
                        }
                    }
                    .accessibilityIdentifier("school-stats-total")
                }
                .padding(12)
            }
        }
        .background(Color(red: 0.93, green: 0.96, blue: 0.98))
        .navigationTitle("今日統計")
        .accessibilityIdentifier("class-statistics")
        .onAppear {
            if tracksStaffActivity {
                viewModel.bumpStaffActivity()
            }
        }
    }
}

private struct ClassStatCard: View {
    let stat: ClassAttendanceStat

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(stat.className)
                    .font(.headline.weight(.semibold))
                Spacer(minLength: 4)
                Text("\(stat.total)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 6) {
                Text("到 \(stat.present)")
                    .foregroundStyle(Color(red: 0.16, green: 0.55, blue: 0.32))
                Spacer(minLength: 4)
                Text("未 \(stat.absent)")
                    .foregroundStyle(Color(red: 0.75, green: 0.28, blue: 0.24))
            }
            .font(.subheadline.weight(.semibold))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(stat.className) 到校 \(stat.present) 未到 \(stat.absent) 全班 \(stat.total)")
    }
}

private struct StatTile: View {
    let title: String
    let value: Int
    let color: Color

    var body: some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.headline)
            Text("\(value)")
                .font(.system(size: 28, weight: .bold, design: .rounded))
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(color, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
