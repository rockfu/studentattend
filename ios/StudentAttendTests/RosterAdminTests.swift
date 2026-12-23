import XCTest
@testable import StudentAttend

@MainActor
final class RosterAdminTests: XCTestCase {
    func testCsvPreviewKeepsLeadingZerosAndReportsRowErrors() {
        let existing = [
            Student(id: "S007", studentNumber: "TEST001", chineseName: "測試卡", englishName: "Test Card", className: "測試", cardNumber: "0007679246")
        ]
        let csv = """
        學號,中文姓名,英文姓名,班別,卡號
        S100,陳小明,Chan Siu Ming,1A,0007679246
        ,缺名字,Missing,1A,1000000099
        S101,李小美,Lee Siu Mei,,123
        """
        let preview = RosterCSV.parse(csv, existing: existing, mode: .upsert)
        XCTAssertEqual(preview.rows.count, 3)
        XCTAssertEqual(preview.rows[0].normalizedCard, "0007679246")
        XCTAssertTrue(preview.rows[0].errors.contains { $0.contains("卡號已屬於") })
        XCTAssertTrue(preview.rows[1].errors.contains("缺少中文姓名") || preview.rows[1].errors.contains("缺少學號"))
        XCTAssertTrue(preview.rows[2].errors.contains("缺少班別"))
        XCTAssertEqual(preview.rows[2].normalizedCard, "0000000123")
    }

    func testEditStudentAndDeleteKeepOtherCards() {
        let roster = SampleRoster(
            schoolName: "示範學校",
            students: [
                Student(id: "S007", studentNumber: "TEST001", chineseName: "測試卡", englishName: "Test Card", className: "測試", cardNumber: "0007679246"),
                Student(id: "S002", studentNumber: "2026002", chineseName: "李小明", englishName: "Lee Siu Ming", className: "1A", cardNumber: "1000000002")
            ]
        )
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let viewModel = AttendanceViewModel(
            roster: roster,
            store: AttendanceStore(fileURL: folder.appendingPathComponent("taps.json")),
            settings: StaffSettingsStore(defaults: UserDefaults(suiteName: UUID().uuidString)!),
            rosterStore: RosterStore(seed: roster, fileURL: folder.appendingPathComponent("roster.json")),
            photoStore: PhotoStore(folder: folder.appendingPathComponent("photos", isDirectory: true)),
            auditStore: AuditStore(fileURL: folder.appendingPathComponent("audit.json")),
            idleDelayNanoseconds: 60_000_000_000
        )

        var student = viewModel.students[1]
        student.chineseName = "李小明二"
        XCTAssertNil(viewModel.saveStudent(student))
        viewModel.deleteStudent(viewModel.students[1])
        viewModel.submitRawCard("0007679246")
        guard case .success(let tapped, _) = viewModel.display else {
            return XCTFail("expected real card success")
        }
        XCTAssertEqual(tapped.cardNumber, "0007679246")
        XCTAssertEqual(viewModel.students.count, 1)
    }

    func testChangePinAndExportContainsCard() {
        let roster = SampleRoster(
            schoolName: "示範學校",
            students: [
                Student(id: "S007", studentNumber: "TEST001", chineseName: "測試卡", englishName: "Test Card", className: "測試", cardNumber: "0007679246")
            ]
        )
        let suite = UUID().uuidString
        let settings = StaffSettingsStore(defaults: UserDefaults(suiteName: suite)!)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let viewModel = AttendanceViewModel(
            roster: roster,
            store: AttendanceStore(fileURL: folder.appendingPathComponent("taps.json")),
            settings: settings,
            rosterStore: RosterStore(seed: roster, fileURL: folder.appendingPathComponent("roster.json")),
            photoStore: PhotoStore(folder: folder.appendingPathComponent("photos", isDirectory: true)),
            auditStore: AuditStore(fileURL: folder.appendingPathComponent("audit.json")),
            idleDelayNanoseconds: 60_000_000_000
        )
        XCTAssertNil(viewModel.changePin(current: "1234", newPin: "2468", confirm: "2468"))
        XCTAssertEqual(viewModel.changePin(current: "1234", newPin: "1111", confirm: "1111"), "目前 PIN 不正確")
        XCTAssertTrue(viewModel.exportRosterCSV().text.contains("0007679246"))
        viewModel.submitRawCard("0007679246")
        XCTAssertTrue(viewModel.exportTodayCSV().text.contains("0007679246"))
        XCTAssertTrue(viewModel.exportTodayCSV().text.contains("成功"))
    }
}
