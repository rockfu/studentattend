import Foundation

enum StaffProtectedAction: String, CaseIterable, Identifiable {
    case importData
    case exportData
    case deleteStudent
    case editStudent

    var id: String { rawValue }

    var title: String {
        switch self {
        case .importData: return "匯入"
        case .exportData: return "匯出"
        case .deleteStudent: return "刪除學生"
        case .editStudent: return "編輯學生資料"
        }
    }
}

final class StaffSettingsStore {
    static let defaultPin = "1234"
    static let defaultLateTime = "08:15"
    static let defaultIdleLockSeconds = 120

    private let defaults: UserDefaults
    private let pinKey = "staff.pin"
    private let schoolNameKey = "staff.schoolName"
    private let lateTimeKey = "staff.lateTime"
    private let idleKey = "staff.idleLockSeconds"
    private let photoRuleKey = "staff.photoRule"
    private let deviceNameKey = "staff.deviceName"
    private let drivePhotoLinkKey = "staff.drivePhotoLink"
    private let googleSheetLinkKey = "staff.googleSheetLink"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var pin: String {
        let stored = defaults.string(forKey: pinKey)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return stored.isEmpty ? Self.defaultPin : stored
    }

    func setPin(_ pin: String) {
        defaults.set(pin, forKey: pinKey)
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

    var idleLockSeconds: Int {
        let stored = defaults.object(forKey: idleKey) as? Int
        return stored ?? Self.defaultIdleLockSeconds
    }

    func setIdleLockSeconds(_ value: Int) {
        defaults.set(max(value, 0), forKey: idleKey)
    }

    var photoRule: String {
        let stored = defaults.string(forKey: photoRuleKey)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return stored.isEmpty ? PhotoFileName.defaultRule : stored
    }

    func setPhotoRule(_ value: String) {
        defaults.set(value.trimmingCharacters(in: .whitespacesAndNewlines), forKey: photoRuleKey)
    }

    var deviceName: String {
        defaults.string(forKey: deviceNameKey) ?? "iPad"
    }

    func setDeviceName(_ value: String) {
        defaults.set(value.trimmingCharacters(in: .whitespacesAndNewlines), forKey: deviceNameKey)
    }

    var drivePhotoLink: String {
        defaults.string(forKey: drivePhotoLinkKey) ?? ""
    }

    func setDrivePhotoLink(_ value: String) {
        defaults.set(value.trimmingCharacters(in: .whitespacesAndNewlines), forKey: drivePhotoLinkKey)
    }

    var googleSheetLink: String {
        defaults.string(forKey: googleSheetLinkKey) ?? ""
    }

    func setGoogleSheetLink(_ value: String) {
        defaults.set(value.trimmingCharacters(in: .whitespacesAndNewlines), forKey: googleSheetLinkKey)
    }

    func requiresPin(for action: StaffProtectedAction) -> Bool {
        if defaults.object(forKey: pinFlagKey(action)) == nil {
            return true
        }
        return defaults.bool(forKey: pinFlagKey(action))
    }

    func setRequiresPin(_ required: Bool, for action: StaffProtectedAction) {
        defaults.set(required, forKey: pinFlagKey(action))
    }

    func matches(pin candidate: String) -> Bool {
        candidate == pin
    }

    private func pinFlagKey(_ action: StaffProtectedAction) -> String {
        "staff.requirePin.\(action.rawValue)"
    }
}
