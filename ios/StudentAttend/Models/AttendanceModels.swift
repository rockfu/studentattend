import Foundation

enum TapOutcome: String, Codable, Equatable {
    case success
    case duplicate
    case unknown
}

struct TapRecord: Codable, Identifiable, Equatable {
    let id: UUID
    let cardNumber: String
    let studentId: String?
    let timestamp: Date
    let outcome: TapOutcome
}

enum AttendanceDisplay: Equatable {
    case idle
    case success(student: Student, tappedAt: Date)
    case duplicate(student: Student, firstTappedAt: Date)
    case unknown(cardNumber: String)
    case invalid(message: String)
}

enum StaffGate: Equatable {
    case locked
    case pin
    case settings
}
