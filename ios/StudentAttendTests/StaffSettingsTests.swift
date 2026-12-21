import XCTest
@testable import StudentAttend

@MainActor
final class StaffSettingsTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var storeURL: URL!
    private var rosterURL: URL!

    override func setUp() {
        super.setUp()
        suiteName = "staff-settings-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
        storeURL = FileManager.default.temporaryDirectory.appendingPathComponent("taps-\(UUID().uuidString).json")
        rosterURL = FileManager.default.temporaryDirectory.appendingPathComponent("roster-\(UUID().uuidString).json")
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: storeURL)
        try? FileManager.default.removeItem(at: rosterURL)
        super.tearDown()
    }

    func testDefaultPinUnlocksAndWrongPinStaysLocked() {
        let viewModel = makeViewModel()
        viewModel.openStaffPin()
        XCTAssertEqual(viewModel.staffGate, .pin)

        viewModel.pinInput = "0000"
        viewModel.submitStaffPin()
        XCTAssertEqual(viewModel.staffGate, .pin)
        XCTAssertEqual(viewModel.pinError, "PIN 不正確")

        viewModel.pinInput = "1234"
        viewModel.submitStaffPin()
        XCTAssertEqual(viewModel.staffGate, .settings)
    }

    func testLeavingSettingsLocksAgain() {
        let viewModel = makeViewModel()
        viewModel.openStaffPin()
        viewModel.pinInput = "1234"
        viewModel.submitStaffPin()
        viewModel.lockStaffSettings()
        XCTAssertEqual(viewModel.staffGate, .locked)
    }

    func testSchoolNameAndLateTimePersist() {
        let settings = StaffSettingsStore(defaults: defaults)
        let viewModel = makeViewModel(settings: settings)
        viewModel.updateSchoolName("測試小學")
        viewModel.updateLateTime("08:30")
        XCTAssertEqual(viewModel.schoolName, "測試小學")
        XCTAssertEqual(viewModel.lateTime, "08:30")

        let reloaded = makeViewModel(settings: StaffSettingsStore(defaults: defaults))
        XCTAssertEqual(reloaded.schoolName, "測試小學")
        XCTAssertEqual(reloaded.lateTime, "08:30")
    }

    func testCardsStillWorkWhileSettingsStayLocked() {
        let viewModel = makeViewModel()
        viewModel.submitRawCard("0007679246")
        guard case .success(let student, _) = viewModel.display else {
            return XCTFail("expected real card success")
        }
        XCTAssertEqual(student.cardNumber, "0007679246")
        XCTAssertEqual(viewModel.staffGate, .locked)
    }

    private func makeViewModel(settings: StaffSettingsStore? = nil) -> AttendanceViewModel {
        let roster = SampleRoster(
            schoolName: "示範學校",
            students: [
                Student(
                    id: "S007",
                    studentNumber: "TEST001",
                    chineseName: "測試卡",
                    englishName: "Test Card",
                    className: "測試",
                    cardNumber: "0007679246"
                )
            ]
        )
        return AttendanceViewModel(
            roster: roster,
            store: AttendanceStore(fileURL: storeURL),
            settings: settings ?? StaffSettingsStore(defaults: defaults),
            rosterStore: RosterStore(seed: roster, fileURL: rosterURL),
            photoStore: PhotoStore(folder: FileManager.default.temporaryDirectory.appendingPathComponent("photos-\(UUID().uuidString)", isDirectory: true)),
            auditStore: AuditStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent("audit-\(UUID().uuidString).json")),
            idleDelayNanoseconds: 60_000_000_000
        )
    }
}
