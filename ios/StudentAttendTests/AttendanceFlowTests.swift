import XCTest
@testable import StudentAttend

@MainActor
final class AttendanceFlowTests: XCTestCase {
    private var storeURL: URL!

    override func setUp() {
        super.setUp()
        storeURL = FileManager.default.temporaryDirectory.appendingPathComponent("taps-\(UUID().uuidString).json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: storeURL)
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
        let store = AttendanceStore(fileURL: storeURL)
        let viewModel = AttendanceViewModel(roster: roster, store: store, idleDelayNanoseconds: 60_000_000_000)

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
}
