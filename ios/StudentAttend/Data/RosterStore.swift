import Foundation

final class RosterStore {
    private let fileURL: URL
    private let backupURL: URL
    private(set) var roster: SampleRoster

    init(seed: SampleRoster, fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            self.fileURL = folder.appendingPathComponent("roster.json")
        }
        try? FileManager.default.createDirectory(at: self.fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        self.backupURL = self.fileURL.deletingLastPathComponent().appendingPathComponent("roster-backup.json")
        if let saved = Self.read(from: self.fileURL) {
            self.roster = saved
        } else {
            self.roster = seed
            persist()
        }
    }

    func replace(_ next: SampleRoster) {
        roster = next
        persist()
    }

    func backup() {
        try? FileManager.default.removeItem(at: backupURL)
        try? FileManager.default.copyItem(at: fileURL, to: backupURL)
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(roster) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    private static func read(from url: URL) -> SampleRoster? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(SampleRoster.self, from: data)
    }
}
