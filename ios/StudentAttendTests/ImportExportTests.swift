import XCTest
import Compression
@testable import StudentAttend

@MainActor
final class ImportExportTests: XCTestCase {
    func testXlsxConvertsToRosterCSVAndKeepsLeadingZeros() throws {
        let shared = """
        <?xml version="1.0" encoding="UTF-8"?>
        <sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" count="6" uniqueCount="6">
          <si><t>學號</t></si>
          <si><t>中文姓名</t></si>
          <si><t>英文姓名</t></si>
          <si><t>班別</t></si>
          <si><t>卡號</t></si>
          <si><t>測試卡</t></si>
          <si><t>Test Card</t></si>
          <si><t>測試</t></si>
          <si><t>TEST001</t></si>
          <si><t>0007679246</t></si>
        </sst>
        """
        let sheet = """
        <?xml version="1.0" encoding="UTF-8"?>
        <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
          <sheetData>
            <row r="1">
              <c r="A1" t="s"><v>0</v></c>
              <c r="B1" t="s"><v>1</v></c>
              <c r="C1" t="s"><v>2</v></c>
              <c r="D1" t="s"><v>3</v></c>
              <c r="E1" t="s"><v>4</v></c>
            </row>
            <row r="2">
              <c r="A2" t="s"><v>8</v></c>
              <c r="B2" t="s"><v>5</v></c>
              <c r="C2" t="s"><v>6</v></c>
              <c r="D2" t="s"><v>7</v></c>
              <c r="E2" t="s"><v>9</v></c>
            </row>
          </sheetData>
        </worksheet>
        """
        let xlsx = ZipArchive.storedArchive(files: [
            ("xl/sharedStrings.xml", Data(shared.utf8)),
            ("xl/worksheets/sheet1.xml", Data(sheet.utf8)),
        ])
        let csv = try SpreadsheetImport.csvFromXLSX(xlsx)
        let preview = RosterCSV.parse(csv, existing: [], mode: .upsert)
        XCTAssertEqual(preview.validRows.count, 1)
        XCTAssertEqual(preview.validRows[0].normalizedCard, "0007679246")
        XCTAssertEqual(preview.validRows[0].chineseName, "測試卡")

        let deflated = try deflatedArchive(files: [
            ("xl/sharedStrings.xml", Data(shared.utf8)),
            ("xl/worksheets/sheet1.xml", Data(sheet.utf8)),
        ])
        let deflatedCSV = try SpreadsheetImport.csvFromXLSX(deflated)
        let deflatedPreview = RosterCSV.parse(deflatedCSV, existing: [], mode: .upsert)
        XCTAssertEqual(deflatedPreview.validRows[0].normalizedCard, "0007679246")
    }

    func testZipPhotoMatchUsesFilenameRule() throws {
        let jpeg = Data([0xFF, 0xD8, 0xFF, 0xD9])
        let zip = ZipArchive.storedArchive(files: [
            ("photos/TEST001.jpg", jpeg),
            ("photos/missing.jpg", jpeg),
        ])
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("photos-\(UUID().uuidString).zip")
        try zip.write(to: url)
        let files = try SpreadsheetImport.photoFiles(fromZip: url)
        XCTAssertEqual(Set(files.map(\.name)), Set(["TEST001.jpg", "missing.jpg"]))

        let roster = SampleRoster(
            schoolName: "示範學校",
            students: [
                Student(id: "S007", studentNumber: "TEST001", chineseName: "測試卡", englishName: "Test Card", className: "測試", cardNumber: "0007679246")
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
        let result = try viewModel.importPhotoZip(at: url)
        XCTAssertEqual(result.matched, 1)
        XCTAssertEqual(result.unmatched, ["missing.jpg"])
        XCTAssertEqual(viewModel.students[0].cardNumber, "0007679246")
    }

    func testClassStatisticsGroupByGradeThenClass() {
        let students = [
            Student(id: "S001", studentNumber: "2026001", chineseName: "陳大文", englishName: "Chan Tai Man", className: "1A", cardNumber: "1000000001"),
            Student(id: "S002", studentNumber: "2026002", chineseName: "李小明", englishName: "Lee Siu Ming", className: "1A", cardNumber: "1000000002"),
            Student(id: "S003", studentNumber: "2026003", chineseName: "王美玲", englishName: "Wong Mei Ling", className: "2B", cardNumber: "1000000003"),
            Student(id: "S007", studentNumber: "TEST001", chineseName: "測試卡", englishName: "Test Card", className: "測試", cardNumber: "0007679246"),
        ]
        let stats = ClassStatistics.build(students: students, arrivedIds: ["S001", "S007"])
        XCTAssertEqual(stats.grades.map(\.title), ["1年級", "2年級", "其他"])
        XCTAssertEqual(stats.grades[0].classes[0].className, "1A")
        XCTAssertEqual(stats.grades[0].classes[0].present, 1)
        XCTAssertEqual(stats.grades[0].classes[0].absent, 1)
        XCTAssertEqual(stats.grades[0].classes[0].total, 2)
        XCTAssertEqual(stats.grades[2].classes[0].present, 1)
        XCTAssertEqual(stats.present, 2)
        XCTAssertEqual(stats.absent, 2)
        XCTAssertEqual(stats.total, 4)
    }

    func testDriveLinkParsingAndManualAttendanceCancel() {
        XCTAssertEqual(
            DrivePhotoImport.fileId(in: "https://drive.google.com/file/d/1cEQzit9l-dQpnwChlL-BjofGk8PW4IfM/view"),
            "1cEQzit9l-dQpnwChlL-BjofGk8PW4IfM"
        )
        XCTAssertEqual(
            DrivePhotoImport.folderId(in: "https://drive.google.com/drive/folders/1DfWlpuqrReAY6wPf66knZaQd4mJIdk0i"),
            "1DfWlpuqrReAY6wPf66knZaQd4mJIdk0i"
        )
        XCTAssertEqual(
            DrivePhotoImport.fileId(in: "請看 https://drive.google.com/open?id=1cEQzit9l-dQpnwChlL-BjofGk8PW4IfM"),
            "1cEQzit9l-dQpnwChlL-BjofGk8PW4IfM"
        )
        XCTAssertEqual(
            GoogleSheetImport.spreadsheetId(in: "https://docs.google.com/spreadsheets/d/1BxiMVs0XRA5nFMdKvBdBZjgmUUqptlbs74OgvE2upms/edit#gid=0"),
            "1BxiMVs0XRA5nFMdKvBdBZjgmUUqptlbs74OgvE2upms"
        )
        XCTAssertEqual(
            GoogleSheetImport.exportURL(from: "https://docs.google.com/spreadsheets/d/1BxiMVs0XRA5nFMdKvBdBZjgmUUqptlbs74OgvE2upms/edit#gid=0")?.absoluteString,
            "https://docs.google.com/spreadsheets/d/1BxiMVs0XRA5nFMdKvBdBZjgmUUqptlbs74OgvE2upms/export?format=csv&gid=0"
        )
        XCTAssertEqual(
            GoogleSheetImport.exportURL(from: "https://docs.google.com/spreadsheets/d/1wKarkGVwMnNa85zUb78aqeqlr4gMQ6_ppIxM6CAox4M/edit?usp=sharing")?.absoluteString,
            "https://docs.google.com/spreadsheets/d/1wKarkGVwMnNa85zUb78aqeqlr4gMQ6_ppIxM6CAox4M/export?format=csv"
        )
        XCTAssertEqual(
            DrivePhotoImport.fileId(in: "https://drive.google.com/file/d/1DSwZTg-x4SGDiZJRBm7QAn1BBUqACwRc/view?usp=sharing"),
            "1DSwZTg-x4SGDiZJRBm7QAn1BBUqACwRc"
        )
        let jpeg = Data([0xFF, 0xD8, 0xFF, 0xD9])
        let zip = ZipArchive.storedArchive(files: [
            ("2026001.jpg", jpeg),
            ("__MACOSX/._2026001.jpg", Data([0x00, 0x05])),
        ])
        XCTAssertTrue(SpreadsheetImport.looksLikeZip(zip))
        XCTAssertEqual(try SpreadsheetImport.photoFiles(fromZip: zip).map(\.name), ["2026001.jpg"])

        let roster = SampleRoster(
            schoolName: "示範學校",
            students: [
                Student(id: "S007", studentNumber: "TEST001", chineseName: "測試卡", englishName: "Test Card", className: "測試", cardNumber: "0007679246")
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
        viewModel.markPresent(roster.students[0])
        XCTAssertEqual(viewModel.arrivedCount, 1)
        XCTAssertTrue(viewModel.isPresentToday(roster.students[0]))
        viewModel.cancelAttendance(roster.students[0])
        XCTAssertEqual(viewModel.arrivedCount, 0)
        XCTAssertFalse(viewModel.isPresentToday(roster.students[0]))
        viewModel.submitRawCard("0007679246")
        guard case .success = viewModel.display else {
            return XCTFail("card flow should still work after manual cancel")
        }
    }

    private func deflatedArchive(files: [(String, Data)]) throws -> Data {
        var local = Data()
        var central = Data()
        var offsets: [Int] = []
        for (name, raw) in files {
            offsets.append(local.count)
            let compressed = try deflate(raw)
            let nameData = Data(name.utf8)
            local.append(contentsOf: uint32(0x04034b50))
            local.append(contentsOf: uint16(20))
            local.append(contentsOf: uint16(0))
            local.append(contentsOf: uint16(8))
            local.append(contentsOf: uint16(0))
            local.append(contentsOf: uint16(0))
            local.append(contentsOf: uint32(0))
            local.append(contentsOf: uint32(UInt32(compressed.count)))
            local.append(contentsOf: uint32(UInt32(raw.count)))
            local.append(contentsOf: uint16(UInt16(nameData.count)))
            local.append(contentsOf: uint16(0))
            local.append(nameData)
            local.append(compressed)
        }
        let centralStart = local.count
        for (index, file) in files.enumerated() {
            let compressed = try deflate(file.1)
            let nameData = Data(file.0.utf8)
            central.append(contentsOf: uint32(0x02014b50))
            central.append(contentsOf: uint16(20))
            central.append(contentsOf: uint16(20))
            central.append(contentsOf: uint16(0))
            central.append(contentsOf: uint16(8))
            central.append(contentsOf: uint16(0))
            central.append(contentsOf: uint16(0))
            central.append(contentsOf: uint32(0))
            central.append(contentsOf: uint32(UInt32(compressed.count)))
            central.append(contentsOf: uint32(UInt32(file.1.count)))
            central.append(contentsOf: uint16(UInt16(nameData.count)))
            central.append(contentsOf: uint16(0))
            central.append(contentsOf: uint16(0))
            central.append(contentsOf: uint16(0))
            central.append(contentsOf: uint16(0))
            central.append(contentsOf: uint32(0))
            central.append(contentsOf: uint32(UInt32(offsets[index])))
            central.append(nameData)
        }
        var eocd = Data()
        eocd.append(contentsOf: uint32(0x06054b50))
        eocd.append(contentsOf: uint16(0))
        eocd.append(contentsOf: uint16(0))
        eocd.append(contentsOf: uint16(UInt16(files.count)))
        eocd.append(contentsOf: uint16(UInt16(files.count)))
        eocd.append(contentsOf: uint32(UInt32(central.count)))
        eocd.append(contentsOf: uint32(UInt32(centralStart)))
        eocd.append(contentsOf: uint16(0))
        var archive = Data()
        archive.append(local)
        archive.append(central)
        archive.append(eocd)
        return archive
    }

    private func deflate(_ data: Data) throws -> Data {
        var destination = Data(count: max(data.count * 2, 64))
        let encoded = destination.withUnsafeMutableBytes { destPtr -> Int in
            data.withUnsafeBytes { srcPtr -> Int in
                guard let dest = destPtr.bindMemory(to: UInt8.self).baseAddress,
                      let src = srcPtr.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_encode_buffer(dest, destPtr.count, src, data.count, nil, COMPRESSION_ZLIB)
            }
        }
        XCTAssertGreaterThan(encoded, 0)
        destination.count = encoded
        return destination
    }

    private func uint16(_ value: UInt16) -> [UInt8] {
        [UInt8(value & 0xff), UInt8(value >> 8)]
    }

    private func uint32(_ value: UInt32) -> [UInt8] {
        [UInt8(value & 0xff), UInt8((value >> 8) & 0xff), UInt8((value >> 16) & 0xff), UInt8((value >> 24) & 0xff)]
    }
}
