import Foundation

final class AttendanceStore {
    private let fileURL: URL
    private let calendar: Calendar
    private var records: [TapRecord]

    init(fileURL: URL? = nil, calendar: Calendar = .current) {
        self.calendar = calendar
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            self.fileURL = folder.appendingPathComponent("tap-records.json")
        }
        self.records = Self.read(from: self.fileURL)
    }

    func allRecords() -> [TapRecord] {
        records
    }

    func recordsToday(now: Date = Date()) -> [TapRecord] {
        records.filter { calendar.isDate($0.timestamp, inSameDayAs: now) }
    }

    func firstSuccessToday(studentId: String, now: Date = Date()) -> TapRecord? {
        recordsToday(now: now).first { $0.studentId == studentId && $0.outcome == .success }
    }

    func uniqueArrivedCountToday(now: Date = Date()) -> Int {
        Set(recordsToday(now: now).compactMap { record -> String? in
            guard record.outcome == .success || record.outcome == .duplicate else { return nil }
            return record.studentId
        }).count
    }

    @discardableResult
    func append(_ record: TapRecord) -> TapRecord {
        records.append(record)
        persist()
        return record
    }

    func removeTodayAttendance(studentId: String, now: Date = Date()) {
        records.removeAll { record in
            calendar.isDate(record.timestamp, inSameDayAs: now) && record.studentId == studentId
        }
        persist()
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(records) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    private static func read(from url: URL) -> [TapRecord] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([TapRecord].self, from: data)) ?? []
    }
}
