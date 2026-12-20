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

    let roster: SampleRoster
    private let store: AttendanceStore
    private let studentsByCard: [String: Student]
    private var idleTask: Task<Void, Never>?
    private let idleDelayNanoseconds: UInt64

    init(
        roster: SampleRoster = SampleRosterLoader.load(),
        store: AttendanceStore = AttendanceStore(),
        idleDelayNanoseconds: UInt64 = 4_000_000_000
    ) {
        self.roster = roster
        self.store = store
        self.idleDelayNanoseconds = idleDelayNanoseconds
        self.schoolName = roster.schoolName
        self.rosterCount = roster.students.count
        self.studentsByCard = Dictionary(
            uniqueKeysWithValues: roster.students.compactMap { student in
                guard let card = CardNumber.normalize(student.cardNumber) else { return nil }
                return (card, student)
            }
        )
        refreshCounts()
    }

    func submitRawCard(_ raw: String) {
        guard let card = CardNumber.normalize(raw) else {
            show(.invalid(message: "請輸入 10 位卡號"))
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
