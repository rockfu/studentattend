import Foundation

final class StaffSettingsStore {
    static let defaultPin = "1234"
    static let defaultLateTime = "08:15"

    private let defaults: UserDefaults
    private let pinKey = "staff.pin"
    private let schoolNameKey = "staff.schoolName"
    private let lateTimeKey = "staff.lateTime"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var pin: String {
        let stored = defaults.string(forKey: pinKey)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return stored.isEmpty ? Self.defaultPin : stored
    }

    func schoolName(fallback: String) -> String {
        let stored = defaults.string(forKey: schoolNameKey)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return stored.isEmpty ? fallback : stored
    }

    func setSchoolName(_ name: String) {
        defaults.set(name.trimmingCharacters(in: .whitespacesAndNewlines), forKey: schoolNameKey)
    }

    var lateTime: String {
        let stored = defaults.string(forKey: lateTimeKey)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return stored.isEmpty ? Self.defaultLateTime : stored
    }

    func setLateTime(_ value: String) {
        defaults.set(value, forKey: lateTimeKey)
    }

    func matches(pin candidate: String) -> Bool {
        candidate == pin
    }
}
