import Foundation
import SwiftUI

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

    let roster: SampleRoster
    private let store: AttendanceStore
    private let settings: StaffSettingsStore
    private let studentsByCard: [String: Student]
    private var idleTask: Task<Void, Never>?
    private let idleDelayNanoseconds: UInt64

    init(
        roster: SampleRoster = SampleRosterLoader.load(),
        store: AttendanceStore = AttendanceStore(),
        settings: StaffSettingsStore = StaffSettingsStore(),
        idleDelayNanoseconds: UInt64 = 4_000_000_000
    ) {
        self.roster = roster
        self.store = store
        self.settings = settings
        self.idleDelayNanoseconds = idleDelayNanoseconds
        self.schoolName = settings.schoolName(fallback: roster.schoolName)
        self.lateTime = settings.lateTime
        self.rosterCount = roster.students.count
        self.studentsByCard = Dictionary(
            uniqueKeysWithValues: roster.students.compactMap { student in
                guard let card = CardNumber.normalize(student.cardNumber) else { return nil }
                return (card, student)
            }
        )
        refreshCounts()
    }

    var isStaffAreaOpen: Bool {
        staffGate != .locked
    }

    func openStaffPin() {
        pinInput = ""
        pinError = nil
        staffGate = .pin
        isTestFieldFocused = false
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
        } else {
            pinInput = ""
            pinError = "PIN 不正確"
        }
    }

    func lockStaffSettings() {
        pinInput = ""
        pinError = nil
        staffGate = .locked
        schoolName = settings.schoolName(fallback: roster.schoolName)
        lateTime = settings.lateTime
    }

    func updateSchoolName(_ name: String) {
        settings.setSchoolName(name)
        schoolName = settings.schoolName(fallback: roster.schoolName)
    }

    func updateLateTime(_ value: String) {
        settings.setLateTime(value)
        lateTime = settings.lateTime
    }

    func submitRawCard(_ raw: String) {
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
        rosterCount = roster.students.count
    }

    private func process(cardNumber: String, now: Date = Date()) {
        if let student = studentsByCard[cardNumber] {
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
