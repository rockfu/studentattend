import Foundation

enum CardNumber {
    /// Keep digits only and preserve leading zeros.
    /// Values shorter than 10 digits are left-padded so existing sample cards still match.
    /// Longer values are kept in full and are not truncated to 10 digits.
    static func normalize(_ raw: String) -> String? {
        let digits = raw.filter(\.isNumber)
        guard !digits.isEmpty else { return nil }
        if digits.count < 10 {
            return String(repeating: "0", count: 10 - digits.count) + digits
        }
        return digits
    }
}
