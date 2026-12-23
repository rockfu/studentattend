import Foundation

struct AuditEntry: Codable, Equatable {
    let id: UUID
    let timestamp: Date
    let action: String
    let detail: String
}

final class AuditStore {
    private let fileURL: URL
    private var entries: [AuditEntry]

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            self.fileURL = folder.appendingPathComponent("audit-log.json")
        }
        self.entries = Self.read(from: self.fileURL)
    }

    func append(action: String, detail: String, now: Date = Date()) {
        entries.append(AuditEntry(id: UUID(), timestamp: now, action: action, detail: detail))
        persist()
    }

    func all() -> [AuditEntry] {
        entries
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(entries) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    private static func read(from url: URL) -> [AuditEntry] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([AuditEntry].self, from: data)) ?? []
    }
}
