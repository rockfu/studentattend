import XCTest
@testable import StudentAttend

@MainActor
final class AttendanceFlowTests: XCTestCase {
    private var storeURL: URL!
    private var rosterURL: URL!

    override func setUp() {
        super.setUp()
        storeURL = FileManager.default.temporaryDirectory.appendingPathComponent("taps-\(UUID().uuidString).json")
        rosterURL = FileManager.default.temporaryDirectory.appendingPathComponent("roster-\(UUID().uuidString).json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: storeURL)
        try? FileManager.default.removeItem(at: rosterURL)
        super.tearDown()
    }

    func testSuccessDuplicateAndUnknown() {
        let roster = SampleRoster(
            schoolName: "示範學校",
            students: [
                Student(
                    id: "S001",
                    studentNumber: "2026001",
                    chineseName: "陳大文",
                    englishName: "Chan Tai Man",
                    className: "1A",
                    cardNumber: "1000000001"
                )
            ]
        )
        let viewModel = makeViewModel(roster: roster)

        viewModel.submitRawCard("1000000001")
        guard case .success(let student, _) = viewModel.display else {
            return XCTFail("expected success")
        }
        XCTAssertEqual(student.chineseName, "陳大文")
        XCTAssertEqual(viewModel.arrivedCount, 1)

        viewModel.submitRawCard("1000000001")
        guard case .duplicate = viewModel.display else {
            return XCTFail("expected duplicate")
        }
        XCTAssertEqual(viewModel.arrivedCount, 1)

        viewModel.submitRawCard("9999999999")
        guard case .unknown(let card) = viewModel.display else {
            return XCTFail("expected unknown")
        }
        XCTAssertEqual(card, "9999999999")
        XCTAssertEqual(viewModel.arrivedCount, 1)
        XCTAssertEqual(viewModel.rosterCount, 1)
    }

    func testRealCardWithLeadingZerosSucceedsAndElevenDigitValueDoesNot() {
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
                ),
                Student(
                    id: "S002",
                    studentNumber: "2026002",
                    chineseName: "李小明",
                    englishName: "Lee Siu Ming",
                    className: "1A",
                    cardNumber: "1000000002"
                )
            ]
        )
        let viewModel = makeViewModel(roster: roster)

        viewModel.submitRawCard("0007679246")
        guard case .success(let student, _) = viewModel.display else {
            return XCTFail("expected real card success")
        }
        XCTAssertEqual(student.chineseName, "測試卡")
        XCTAssertEqual(student.cardNumber, "0007679246")

        viewModel.submitRawCard("00007679246")
        guard case .unknown(let card) = viewModel.display else {
            return XCTFail("expected unregistered 11-digit card")
        }
        XCTAssertEqual(card, "00007679246")

        viewModel.submitRawCard("1000000002")
        guard case .success(let sample, _) = viewModel.display else {
            return XCTFail("expected sample card success")
        }
        XCTAssertEqual(sample.chineseName, "李小明")
    }

    private func makeViewModel(roster: SampleRoster) -> AttendanceViewModel {
        AttendanceViewModel(
            roster: roster,
            store: AttendanceStore(fileURL: storeURL),
            settings: StaffSettingsStore(defaults: UserDefaults(suiteName: UUID().uuidString)!),
            rosterStore: RosterStore(seed: roster, fileURL: rosterURL),
            photoStore: PhotoStore(folder: FileManager.default.temporaryDirectory.appendingPathComponent("photos-\(UUID().uuidString)", isDirectory: true)),
            auditStore: AuditStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent("audit-\(UUID().uuidString).json")),
            idleDelayNanoseconds: 60_000_000_000
        )
    }
}
