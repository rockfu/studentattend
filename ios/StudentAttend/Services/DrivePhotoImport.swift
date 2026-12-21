import Foundation

enum DrivePhotoImportError: LocalizedError {
    case invalidLink
    case privateFile
    case empty
    case unreadable

    var errorDescription: String? {
        switch self {
        case .invalidLink: return "請貼上 Google Drive 相片或資料夾連結"
        case .privateFile: return "未能讀取私人 Google Drive 檔案。請把連結設為知道連結的人可檢視，或改用 ZIP 匯入。"
        case .empty: return "這個連結沒有相片"
        case .unreadable: return "未能下載 Google Drive 相片"
        }
    }
}

enum DrivePhotoImport {
    static func files(from link: String) async throws -> [(name: String, data: Data)] {
        let trimmed = link.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw DrivePhotoImportError.invalidLink }
        if let folderId = folderId(in: trimmed) {
            return try await folderFiles(folderId: folderId)
        }
        if let fileId = fileId(in: trimmed) {
            let file = try await downloadFile(id: fileId, fallbackName: "drive-photo.jpg")
            return [file]
        }
        throw DrivePhotoImportError.invalidLink
    }

    static func fileId(in link: String) -> String? {
        let patterns = [
            #"\/file\/d\/([a-zA-Z0-9_-]+)"#,
            #"[?&]id=([a-zA-Z0-9_-]+)"#,
            #"\/d\/([a-zA-Z0-9_-]+)"#,
        ]
        for pattern in patterns {
            if let id = firstMatch(pattern, in: link) { return id }
        }
        if link.range(of: #"^[a-zA-Z0-9_-]{20,}$"#, options: .regularExpression) != nil {
            return link
        }
        return nil
    }

    static func folderId(in link: String) -> String? {
        firstMatch(#"\/folders\/([a-zA-Z0-9_-]+)"#, in: link)
    }

    private static func folderFiles(folderId: String) async throws -> [(name: String, data: Data)] {
        guard let url = URL(string: "https://drive.google.com/embeddedfolderview?id=\(folderId)#list") else {
            throw DrivePhotoImportError.invalidLink
        }
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw DrivePhotoImportError.unreadable
        }
        guard let html = String(data: data, encoding: .utf8) else {
            throw DrivePhotoImportError.unreadable
        }
        if html.contains("accounts.google.com") || html.localizedCaseInsensitiveContains("Sign in") {
            throw DrivePhotoImportError.privateFile
        }
        let entries = folderEntries(in: html)
        if entries.isEmpty { throw DrivePhotoImportError.empty }
        var files: [(name: String, data: Data)] = []
        for entry in entries {
            files.append(try await downloadFile(id: entry.id, fallbackName: entry.name))
        }
        return files
    }

    private static func folderEntries(in html: String) -> [(id: String, name: String)] {
        let pattern = #"\/file\/d\/([a-zA-Z0-9_-]+)[^>]*>[\s\S]*?flip-entry-title[^>]*>([^<]+)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(html.startIndex..<html.endIndex, in: html)
        return regex.matches(in: html, range: range).compactMap { match in
            guard match.numberOfRanges >= 3,
                  let idRange = Range(match.range(at: 1), in: html),
                  let nameRange = Range(match.range(at: 2), in: html) else { return nil }
            return (String(html[idRange]), String(html[nameRange]).trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }

    private static func downloadFile(id: String, fallbackName: String) async throws -> (name: String, data: Data) {
        let urls = [
            "https://drive.google.com/uc?export=download&id=\(id)",
            "https://drive.google.com/thumbnail?id=\(id)&sz=w1000",
        ]
        var lastError: Error = DrivePhotoImportError.unreadable
        for raw in urls {
            guard let url = URL(string: raw) else { continue }
            do {
                var request = URLRequest(url: url)
                request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
                let (data, response) = try await URLSession.shared.data(for: request)
                let http = response as? HTTPURLResponse
                let mime = http?.value(forHTTPHeaderField: "Content-Type") ?? ""
                if mime.contains("text/html") || String(data: data.prefix(32), encoding: .utf8)?.contains("<html") == true {
                    throw DrivePhotoImportError.privateFile
                }
                guard !data.isEmpty, looksLikeImage(data) else {
                    throw DrivePhotoImportError.unreadable
                }
                let name = fileName(from: http, fallback: fallbackName)
                return (name, data)
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    private static func fileName(from response: HTTPURLResponse?, fallback: String) -> String {
        let disposition = response?.value(forHTTPHeaderField: "Content-Disposition") ?? ""
        if let range = disposition.range(of: "filename=") {
            var name = String(disposition[range.upperBound...])
            name = name.trimmingCharacters(in: CharacterSet(charactersIn: "\"; "))
            if !name.isEmpty { return name }
        }
        return fallback
    }

    private static func looksLikeImage(_ data: Data) -> Bool {
        if data.starts(with: [0xFF, 0xD8, 0xFF]) { return true }
        if data.starts(with: [0x89, 0x50, 0x4E, 0x47]) { return true }
        if data.count > 12, String(data: data.subdata(in: 8..<12), encoding: .ascii) == "WEBP" { return true }
        return false
    }

    private static func firstMatch(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: range), match.numberOfRanges >= 2,
              let idRange = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[idRange])
    }
}
