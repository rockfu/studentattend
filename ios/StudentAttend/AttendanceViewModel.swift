import Foundation
import SwiftUI
import UIKit

@MainActor
final class AttendanceViewModel: ObservableObject {
    @Published var display: AttendanceDisplay = .idle
    @Published var arrivedCount: Int = 0
    @Published var rosterCount: Int = 0
    @Published var schoolName: String = ""
    @Published var testCardNumber: String = ""
    @Published var isTestFieldFocused: Bool = false
    @Published var staffGate: StaffGate = .locked
    @Published var pinInput: String = ""
    @Published var pinError: String?
    @Published var lateTime: String = StaffSettingsStore.defaultLateTime
    @Published var students: [Student] = []
    @Published var idleLockSeconds: Int = StaffSettingsStore.defaultIdleLockSeconds
    @Published var photoRule: String = PhotoFileName.defaultRule
    @Published var deviceName: String = "iPad"
    @Published var pendingProtectedAction: StaffProtectedAction?
    @Published var actionPinInput: String = ""
    @Published var actionPinError: String?
    @Published var bindingCard: Bool = false
    @Published var boundCardNumber: String = ""
    @Published var staffMessage: String?
    @Published var drivePhotoLink: String = ""
    @Published var googleSheetLink: String = ""
    @Published var isImportingDrivePhotos = false
    @Published var isImportingGoogleSheet = false

    let seedRoster: SampleRoster
    private let store: AttendanceStore
    private let settings: StaffSettingsStore
    private let rosterStore: RosterStore
    private let photoStore: PhotoStore
    private let auditStore: AuditStore
    private var idleTask: Task<Void, Never>?
    private var staffIdleTask: Task<Void, Never>?
    private let idleDelayNanoseconds: UInt64
    private var pendingActionHandler: (() -> Void)?

    init(
        roster: SampleRoster = SampleRosterLoader.load(),
        store: AttendanceStore = AttendanceStore(),
        settings: StaffSettingsStore = StaffSettingsStore(),
        rosterStore: RosterStore? = nil,
        photoStore: PhotoStore = PhotoStore(),
        auditStore: AuditStore = AuditStore(),
        idleDelayNanoseconds: UInt64 = 4_000_000_000
    ) {
        self.seedRoster = roster
        self.store = store
        self.settings = settings
        self.rosterStore = rosterStore ?? RosterStore(seed: roster)
        self.photoStore = photoStore
        self.auditStore = auditStore
        self.idleDelayNanoseconds = idleDelayNanoseconds
        self.schoolName = settings.schoolName(fallback: self.rosterStore.roster.schoolName)
        self.lateTime = settings.lateTime
        self.idleLockSeconds = settings.idleLockSeconds
        self.photoRule = settings.photoRule
        self.deviceName = settings.deviceName
        self.drivePhotoLink = settings.drivePhotoLink
        self.googleSheetLink = settings.googleSheetLink
        self.students = self.rosterStore.roster.students
        refreshCounts()
    }

    var isStaffAreaOpen: Bool {
        staffGate != .locked
    }

    var hidCaptureActive: Bool {
        if bindingCard { return true }
        return !isTestFieldFocused && staffGate == .locked
    }

    func openStaffPin() {
        pinInput = ""
        pinError = nil
        staffGate = .pin
        isTestFieldFocused = false
    }

    func openStaffSettings() {
        pinInput = ""
        pinError = nil
        staffGate = .settings
        isTestFieldFocused = false
        bumpStaffActivity()
    }

    func cancelStaffPin() {
        pinInput = ""
        pinError = nil
        staffGate = .locked
    }

    func submitStaffPin() {
        if settings.matches(pin: pinInput) {
            pinInput = ""
            pinError = nil
            staffGate = .settings
            refreshCounts()
            bumpStaffActivity()
        } else {
            pinInput = ""
            pinError = "PIN 不正確"
        }
    }

    func lockStaffSettings() {
        pinInput = ""
        pinError = nil
        pendingProtectedAction = nil
        pendingActionHandler = nil
        actionPinInput = ""
        actionPinError = nil
        bindingCard = false
        staffIdleTask?.cancel()
        staffGate = .locked
        schoolName = settings.schoolName(fallback: rosterStore.roster.schoolName)
        lateTime = settings.lateTime
        idleLockSeconds = settings.idleLockSeconds
        photoRule = settings.photoRule
        deviceName = settings.deviceName
        drivePhotoLink = settings.drivePhotoLink
        googleSheetLink = settings.googleSheetLink
    }

    func bumpStaffActivity() {
        staffIdleTask?.cancel()
        let seconds = settings.idleLockSeconds
        guard staffGate == .settings, seconds > 0 else { return }
        staffIdleTask = Task { [seconds] in
            try? await Task.sleep(nanoseconds: UInt64(seconds) * 1_000_000_000)
            guard !Task.isCancelled else { return }
            lockStaffSettings()
        }
    }

    func updateSchoolName(_ name: String) {
        settings.setSchoolName(name)
        schoolName = settings.schoolName(fallback: rosterStore.roster.schoolName)
        bumpStaffActivity()
    }

    func updateLateTime(_ value: String) {
        settings.setLateTime(value)
        lateTime = settings.lateTime
        bumpStaffActivity()
    }

    func updateIdleLockSeconds(_ value: Int) {
        settings.setIdleLockSeconds(value)
        idleLockSeconds = settings.idleLockSeconds
        bumpStaffActivity()
    }

    func updatePhotoRule(_ value: String) {
        settings.setPhotoRule(value)
        photoRule = settings.photoRule
        bumpStaffActivity()
    }

    func updateDeviceName(_ value: String) {
        settings.setDeviceName(value)
        deviceName = settings.deviceName
        bumpStaffActivity()
    }

    func updateDrivePhotoLink(_ value: String) {
        settings.setDrivePhotoLink(value)
        drivePhotoLink = settings.drivePhotoLink
        bumpStaffActivity()
    }

    func updateGoogleSheetLink(_ value: String) {
        settings.setGoogleSheetLink(value)
        googleSheetLink = settings.googleSheetLink
        bumpStaffActivity()
    }

    func importDrivePhotos() async -> String {
        isImportingDrivePhotos = true
        defer { isImportingDrivePhotos = false }
        do {
            let files = try await DrivePhotoImport.files(from: drivePhotoLink)
            let result = importPhotos(files: files)
            if result.matched == 0 && result.unmatched.isEmpty {
                return "這個連結沒有相片。"
            }
            if result.matched == 0 {
                return "已下載相片，但檔名未配對到學生。請把相片檔名改成相片檔名規則，例如 2026001.jpg。未配對：\(result.unmatched.joined(separator: "、"))"
            }
            if result.unmatched.isEmpty {
                return "已從 Google Drive 配對 \(result.matched) 張相片。"
            }
            return "已配對 \(result.matched) 張。未配對：\(result.unmatched.joined(separator: "、"))"
        } catch {
            return error.localizedDescription
        }
    }

    func previewGoogleSheet(mode: CsvImportMode) async throws -> CsvPreview {
        isImportingGoogleSheet = true
        defer { isImportingGoogleSheet = false }
        let text = try await GoogleSheetImport.csvText(from: googleSheetLink)
        return previewCSV(text, mode: mode)
    }

    func isPresentToday(_ student: Student, now: Date = Date()) -> Bool {
        arrivedStudentIds(now: now).contains(student.id)
    }

    func markPresent(_ student: Student, now: Date = Date()) {
        guard !isPresentToday(student, now: now) else { return }
        store.append(
            TapRecord(
                id: UUID(),
                cardNumber: student.cardNumber,
                studentId: student.id,
                timestamp: now,
                outcome: .success
            )
        )
        refreshCounts(now: now)
        auditStore.append(action: "manual-present", detail: "\(student.chineseName) \(student.className)")
    }

    func cancelAttendance(_ student: Student, now: Date = Date()) {
        store.removeTodayAttendance(studentId: student.id, now: now)
        refreshCounts(now: now)
        auditStore.append(action: "cancel-present", detail: "\(student.chineseName) \(student.className)")
    }

    func requiresPin(for action: StaffProtectedAction) -> Bool {
        settings.requiresPin(for: action)
    }

    func setRequiresPin(_ required: Bool, for action: StaffProtectedAction) {
        settings.setRequiresPin(required, for: action)
        objectWillChange.send()
        bumpStaffActivity()
    }

    func changePin(current: String, newPin: String, confirm: String) -> String? {
        guard settings.matches(pin: current) else { return "目前 PIN 不正確" }
        let digits = newPin.filter(\.isNumber)
        guard digits.count >= 4, digits.count <= 8 else { return "新 PIN 要 4 至 8 位數字" }
        guard digits == confirm.filter(\.isNumber) else { return "兩次新 PIN 不一致" }
        settings.setPin(digits)
        auditStore.append(action: "change-pin", detail: "職員已更改 PIN")
        bumpStaffActivity()
        return nil
    }

    func requestProtectedAction(_ action: StaffProtectedAction, perform: @escaping () -> Void) {
        bumpStaffActivity()
        if settings.requiresPin(for: action) {
            pendingProtectedAction = action
            pendingActionHandler = perform
            actionPinInput = ""
            actionPinError = nil
        } else {
            perform()
        }
    }

    func submitActionPin() {
        if settings.matches(pin: actionPinInput) {
            let handler = pendingActionHandler
            pendingProtectedAction = nil
            pendingActionHandler = nil
            actionPinInput = ""
            actionPinError = nil
            handler?()
        } else {
            actionPinInput = ""
            actionPinError = "PIN 不正確"
        }
    }

    func cancelActionPin() {
        pendingProtectedAction = nil
        pendingActionHandler = nil
        actionPinInput = ""
        actionPinError = nil
    }

    func filteredStudents(query: String) -> [Student] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return students }
        return students.filter {
            $0.chineseName.localizedCaseInsensitiveContains(trimmed)
                || $0.englishName.localizedCaseInsensitiveContains(trimmed)
                || $0.className.localizedCaseInsensitiveContains(trimmed)
                || $0.studentNumber.localizedCaseInsensitiveContains(trimmed)
                || $0.cardNumber.contains(trimmed)
        }
    }

    func saveStudent(_ student: Student) -> String? {
        var next = student
        next.chineseName = next.chineseName.trimmingCharacters(in: .whitespacesAndNewlines)
        next.englishName = next.englishName.trimmingCharacters(in: .whitespacesAndNewlines)
        next.className = next.className.trimmingCharacters(in: .whitespacesAndNewlines)
        next.studentNumber = next.studentNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !next.chineseName.isEmpty else { return "請輸入中文姓名" }
        guard !next.className.isEmpty else { return "請輸入班別" }
        guard !next.studentNumber.isEmpty else { return "請輸入學號" }
        guard let card = CardNumber.normalize(next.cardNumber) else { return "請輸入卡號" }
        next.cardNumber = card
        if students.contains(where: { $0.id != next.id && $0.studentNumber == next.studentNumber }) {
            return "學號已存在"
        }
        if students.contains(where: { $0.id != next.id && CardNumber.normalize($0.cardNumber) == card }) {
            return "卡號已屬於其他學生"
        }
        var roster = rosterStore.roster
        if let index = roster.students.firstIndex(where: { $0.id == next.id }) {
            roster.students[index] = next
            auditStore.append(action: "edit-student", detail: "\(next.chineseName) \(next.studentNumber)")
        } else {
            roster.students.append(next)
            auditStore.append(action: "add-student", detail: "\(next.chineseName) \(next.studentNumber)")
        }
        rosterStore.replace(roster)
        students = roster.students
        refreshCounts()
        bumpStaffActivity()
        return nil
    }

    func deleteStudent(_ student: Student) {
        var roster = rosterStore.roster
        roster.students.removeAll { $0.id == student.id }
        photoStore.delete(fileName: student.photoFileName)
        rosterStore.replace(roster)
        students = roster.students
        auditStore.append(action: "delete-student", detail: "\(student.chineseName) \(student.studentNumber)")
        refreshCounts()
        bumpStaffActivity()
    }

    func startBindingCard() {
        bindingCard = true
        boundCardNumber = ""
        staffMessage = "請拍新卡，或在下方輸入卡號"
        bumpStaffActivity()
    }

    func stopBindingCard() {
        bindingCard = false
        bumpStaffActivity()
    }

    func saveStudentPhoto(studentId: String, data: Data) {
        guard let fileName = photoStore.save(data: data, studentId: studentId) else { return }
        var roster = rosterStore.roster
        if let index = roster.students.firstIndex(where: { $0.id == studentId }) {
            roster.students[index].photoFileName = fileName
            rosterStore.replace(roster)
            students = roster.students
        }
        bumpStaffActivity()
    }

    func photoImage(for student: Student) -> UIImage? {
        photoStore.image(for: student.photoFileName)
    }

    func importPhotos(files: [(name: String, data: Data)]) -> (matched: Int, unmatched: [String]) {
        var roster = rosterStore.roster
        var unmatched: [String] = []
        var matched = 0
        for file in files {
            let base = (file.name as NSString).lastPathComponent
            if let index = roster.students.firstIndex(where: {
                PhotoFileName.expectedName(rule: photoRule, student: $0).localizedCaseInsensitiveCompare(base) == .orderedSame
            }) {
                if let saved = photoStore.save(data: file.data, studentId: roster.students[index].id) {
                    roster.students[index].photoFileName = saved
                    matched += 1
                } else {
                    unmatched.append(base)
                }
            } else {
                unmatched.append(base)
            }
        }
        rosterStore.replace(roster)
        students = roster.students
        auditStore.append(action: "import-photos", detail: "配對 \(matched) 張，未配對 \(unmatched.count) 張")
        bumpStaffActivity()
        return (matched, unmatched)
    }

    func previewCSV(_ text: String, mode: CsvImportMode) -> CsvPreview {
        RosterCSV.parse(text, existing: students, mode: mode)
    }

    func previewSpreadsheet(at url: URL, mode: CsvImportMode) throws -> CsvPreview {
        let text = try SpreadsheetImport.csvText(from: url)
        return previewCSV(text, mode: mode)
    }

    func importPhotoZip(at url: URL) throws -> (matched: Int, unmatched: [String]) {
        let files = try SpreadsheetImport.photoFiles(fromZip: url)
        return importPhotos(files: files)
    }

    func arrivedStudentIds(now: Date = Date()) -> Set<String> {
        Set(store.recordsToday(now: now).compactMap { record -> String? in
            guard record.outcome == .success || record.outcome == .duplicate else { return nil }
            return record.studentId
        })
    }

    func classStatistics(now: Date = Date()) -> SchoolAttendanceStat {
        ClassStatistics.build(students: students, arrivedIds: arrivedStudentIds(now: now))
    }

    func applyCSV(_ preview: CsvPreview, mode: CsvImportMode) {
        rosterStore.backup()
        var next = RosterCSV.apply(preview, to: rosterStore.roster, mode: mode)
        next.schoolName = rosterStore.roster.schoolName
        rosterStore.replace(next)
        students = next.students
        auditStore.append(action: "import-csv", detail: "\(mode.title)，有效 \(preview.validRows.count) 行，錯誤 \(preview.errorRows.count) 行")
        refreshCounts()
        bumpStaffActivity()
    }

    func exportRosterCSV() -> (name: String, text: String) {
        (RosterCSV.fileName(prefix: "名單"), RosterCSV.rosterCSV(students))
    }

    func exportTodayCSV(now: Date = Date()) -> (name: String, text: String) {
        (RosterCSV.fileName(prefix: "考勤", now: now), RosterCSV.attendanceCSV(students: students, records: store.recordsToday(now: now)))
    }

    func submitRawCard(_ raw: String) {
        if bindingCard {
            if let card = CardNumber.normalize(raw) {
                boundCardNumber = card
                staffMessage = "已讀取卡號 \(card)"
            } else {
                staffMessage = "未能讀取卡號"
            }
            return
        }
        guard staffGate == .locked else { return }
        guard let card = CardNumber.normalize(raw) else {
            show(.invalid(message: "請輸入卡號"))
            return
        }
        process(cardNumber: card)
    }

    func submitTestField() {
        let raw = testCardNumber
        testCardNumber = ""
        isTestFieldFocused = false
        submitRawCard(raw)
    }

    func refreshCounts(now: Date = Date()) {
        arrivedCount = store.uniqueArrivedCountToday(now: now)
        rosterCount = students.count
    }

    private func studentsByCard() -> [String: Student] {
        Dictionary(
            uniqueKeysWithValues: students.compactMap { student in
                guard let card = CardNumber.normalize(student.cardNumber) else { return nil }
                return (card, student)
            }
        )
    }

    private func process(cardNumber: String, now: Date = Date()) {
        if let student = studentsByCard()[cardNumber] {
            if let first = store.firstSuccessToday(studentId: student.id, now: now) {
                store.append(
                    TapRecord(
                        id: UUID(),
                        cardNumber: cardNumber,
                        studentId: student.id,
                        timestamp: now,
                        outcome: .duplicate
                    )
                )
                FeedbackPlayer.playDuplicate()
                show(.duplicate(student: student, firstTappedAt: first.timestamp))
            } else {
                store.append(
                    TapRecord(
                        id: UUID(),
                        cardNumber: cardNumber,
                        studentId: student.id,
                        timestamp: now,
                        outcome: .success
                    )
                )
                FeedbackPlayer.playSuccess()
                show(.success(student: student, tappedAt: now))
            }
        } else {
            store.append(
                TapRecord(
                    id: UUID(),
                    cardNumber: cardNumber,
                    studentId: nil,
                    timestamp: now,
                    outcome: .unknown
                )
            )
            FeedbackPlayer.playUnknown()
            show(.unknown(cardNumber: cardNumber))
        }
        refreshCounts(now: now)
    }

    private func show(_ next: AttendanceDisplay) {
        display = next
        idleTask?.cancel()
        idleTask = Task { [idleDelayNanoseconds] in
            try? await Task.sleep(nanoseconds: idleDelayNanoseconds)
            guard !Task.isCancelled else { return }
            display = .idle
        }
    }
}
