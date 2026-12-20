import Foundation

enum CardNumber {
    /// Keep digits only, then normalise to a 10-digit EM card number.
    /// Shorter values are left-padded with zeros; longer values keep the last 10 digits.
    static func normalize(_ raw: String) -> String? {
        let digits = raw.filter(\.isNumber)
        guard !digits.isEmpty else { return nil }
        if digits.count == 10 {
            return digits
        }
        if digits.count < 10 {
            return String(repeating: "0", count: 10 - digits.count) + digits
        }
        return String(digits.suffix(10))
    }

    static func isTenDigit(_ value: String) -> Bool {
        value.count == 10 && value.allSatisfy(\.isNumber)
    }
}
