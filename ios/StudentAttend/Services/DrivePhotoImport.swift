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
        let trimmed = extractURL(from: link)
        guard !trimmed.isEmpty else { throw DrivePhotoImportError.invalidLink }
        if let folderId = folderId(in: trimmed) {
            return try await folderFiles(folderId: folderId)
        }
        if let fileId = fileId(in: trimmed) {
            let file = try await downloadFile(id: fileId, fallbackName: "drive-photo.jpg")
            return try expand(file)
        }
        throw DrivePhotoImportError.invalidLink
    }

    static func fileId(in link: String) -> String? {
        let text = extractURL(from: link)
        if folderId(in: text) != nil { return nil }
        let patterns = [
            #"\/file\/d\/([a-zA-Z0-9_-]+)"#,
            #"[?&]id=([a-zA-Z0-9_-]+)"#,
            #"\/d\/([a-zA-Z0-9_-]+)"#,
        ]
        for pattern in patterns {
            if let id = firstMatch(pattern, in: text) { return id }
        }
        if text.range(of: #"^[a-zA-Z0-9_-]{20,}$"#, options: .regularExpression) != nil {
            return text
        }
        return nil
    }

    static func folderId(in link: String) -> String? {
        firstMatch(#"\/folders\/([a-zA-Z0-9_-]+)"#, in: extractURL(from: link))
    }

    static func extractURL(from text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let match = firstMatch(#"(https?:\/\/[^\s]+)"#, in: trimmed) {
            return match.trimmingCharacters(in: CharacterSet(charactersIn: ".,);]>\"'"))
        }
        return trimmed
    }

    private static func folderFiles(folderId: String) async throws -> [(name: String, data: Data)] {
        let urls = [
            "https://drive.google.com/embeddedfolderview?id=\(folderId)#list",
            "https://drive.google.com/embeddedfolderview?id=\(folderId)",
            "https://drive.google.com/drive/folders/\(folderId)",
        ]
        var html = ""
        var sawPrivate = false
        for raw in urls {
            guard let url = URL(string: raw) else { continue }
            do {
                let page = try await fetchText(url: url)
                if looksLikeLogin(page.html, finalURL: page.finalURL) && folderEntries(in: page.html).isEmpty {
                    sawPrivate = true
                    continue
                }
                html = page.html
                if !folderEntries(in: html).isEmpty { break }
            } catch {
                continue
            }
        }
        let entries = folderEntries(in: html)
        if entries.isEmpty {
            throw sawPrivate ? DrivePhotoImportError.privateFile : DrivePhotoImportError.empty
        }
        var files: [(name: String, data: Data)] = []
        for entry in entries {
            files.append(contentsOf: try expand(try await downloadFile(id: entry.id, fallbackName: entry.name)))
        }
        return files
    }

    private static func expand(_ file: (name: String, data: Data)) throws -> [(name: String, data: Data)] {
        guard SpreadsheetImport.looksLikeZip(file.data) else { return [file] }
        let photos = try SpreadsheetImport.photoFiles(fromZip: file.data)
        if photos.isEmpty { throw DrivePhotoImportError.empty }
        return photos
    }

    private static func folderEntries(in html: String) -> [(id: String, name: String)] {
        let patterns = [
            #"\/file\/d\/([a-zA-Z0-9_-]+)[^>]*>[\s\S]*?flip-entry-title[^>]*>([^<]+)"#,
            #"\/file\/d\/([a-zA-Z0-9_-]+)[^>]*>([^<]+)"#,
            #"data-id=\"([a-zA-Z0-9_-]+)\"[^>]*>[\s\S]*?flip-entry-title[^>]*>([^<]+)"#,
        ]
        var seen = Set<String>()
        var entries: [(id: String, name: String)] = []
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            let range = NSRange(html.startIndex..<html.endIndex, in: html)
            for match in regex.matches(in: html, range: range) {
                guard match.numberOfRanges >= 3,
                      let idRange = Range(match.range(at: 1), in: html),
                      let nameRange = Range(match.range(at: 2), in: html) else { continue }
                let id = String(html[idRange])
                let name = String(html[nameRange]).trimmingCharacters(in: .whitespacesAndNewlines)
                guard !id.isEmpty, !name.isEmpty, seen.insert(id).inserted else { continue }
                entries.append((id, name))
            }
            if !entries.isEmpty { break }
        }
        return entries
    }

    private static func downloadFile(id: String, fallbackName: String) async throws -> (name: String, data: Data) {
        let urls = [
            "https://drive.usercontent.google.com/download?id=\(id)&export=download&confirm=t",
            "https://drive.google.com/uc?export=download&id=\(id)&confirm=t",
            "https://drive.google.com/uc?export=download&id=\(id)",
            "https://drive.google.com/thumbnail?id=\(id)&sz=w2000",
            "https://lh3.googleusercontent.com/d/\(id)",
        ]
        var lastError: Error = DrivePhotoImportError.unreadable
        var sawPrivate = false
        for raw in urls {
            guard let url = URL(string: raw) else { continue }
            do {
                var request = URLRequest(url: url)
                request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
                request.timeoutInterval = 30
                let (data, response) = try await URLSession.shared.data(for: request)
                let http = response as? HTTPURLResponse
                if isPrivate(http: http, data: data) {
                    sawPrivate = true
                    lastError = DrivePhotoImportError.privateFile
                    continue
                }
                if looksLikeHTML(data), let html = String(data: data, encoding: .utf8),
                   let confirmURL = confirmDownloadURL(from: html, fileId: id) {
                    let confirmed = try await downloadConfirmed(url: confirmURL, fallbackName: fallbackName)
                    return confirmed
                }
                guard !data.isEmpty, looksLikeImage(data) || SpreadsheetImport.looksLikeZip(data) else {
                    throw DrivePhotoImportError.unreadable
                }
                let name = fileName(from: http, fallback: fallbackName)
                return (name, data)
            } catch {
                lastError = error
            }
        }
        if sawPrivate { throw DrivePhotoImportError.privateFile }
        throw lastError
    }

    private static func downloadConfirmed(url: URL, fallbackName: String) async throws -> (name: String, data: Data) {
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        let http = response as? HTTPURLResponse
        if isPrivate(http: http, data: data) {
            throw DrivePhotoImportError.privateFile
        }
        guard !data.isEmpty, looksLikeImage(data) || SpreadsheetImport.looksLikeZip(data) else {
            throw DrivePhotoImportError.unreadable
        }
        return (fileName(from: http, fallback: fallbackName), data)
    }

    private static func confirmDownloadURL(from html: String, fileId: String) -> URL? {
        if let confirm = firstMatch(#"confirm=([0-9A-Za-z_-]+)"#, in: html) {
            return URL(string: "https://drive.google.com/uc?export=download&id=\(fileId)&confirm=\(confirm)")
        }
        if html.contains("download_warning") || html.localizedCaseInsensitiveContains("virus scan") {
            return URL(string: "https://drive.usercontent.google.com/download?id=\(fileId)&export=download&confirm=t")
        }
        return nil
    }

    private static func fetchText(url: URL) async throws -> (html: String, finalURL: String) {
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 30
        let (data, response) = try await URLSession.shared.data(for: request)
        let http = response as? HTTPURLResponse
        guard let http, (200..<400).contains(http.statusCode) else {
            throw DrivePhotoImportError.unreadable
        }
        guard let html = String(data: data, encoding: .utf8) else {
            throw DrivePhotoImportError.unreadable
        }
        return (html, http.url?.absoluteString ?? url.absoluteString)
    }

    private static func isPrivate(http: HTTPURLResponse?, data: Data) -> Bool {
        if let finalURL = http?.url?.absoluteString.lowercased(),
           finalURL.contains("accounts.google.com") || finalURL.contains("servicelogin") {
            return true
        }
        if http?.statusCode == 401 || http?.statusCode == 403 { return true }
        guard looksLikeHTML(data), let html = String(data: data, encoding: .utf8) else { return false }
        return looksLikeLogin(html, finalURL: http?.url?.absoluteString ?? "")
    }

    private static func looksLikeLogin(_ html: String, finalURL: String) -> Bool {
        let url = finalURL.lowercased()
        if url.contains("accounts.google.com") || url.contains("servicelogin") { return true }
        return html.localizedCaseInsensitiveContains("accounts.google.com/v3/signin")
            || html.localizedCaseInsensitiveContains("ServiceLogin")
            || html.contains("要求存取權")
            || html.localizedCaseInsensitiveContains("request access")
    }

    private static func looksLikeHTML(_ data: Data) -> Bool {
        let prefix = String(data: data.prefix(64), encoding: .utf8)?.lowercased() ?? ""
        return prefix.contains("<html") || prefix.contains("<!doctype html")
    }

    private static func fileName(from response: HTTPURLResponse?, fallback: String) -> String {
        let disposition = response?.value(forHTTPHeaderField: "Content-Disposition") ?? ""
        if let star = firstMatch(#"filename\*=UTF-8''([^;]+)"#, in: disposition) {
            let decoded = star.removingPercentEncoding ?? star
            if !decoded.isEmpty { return decoded }
        }
        if let range = disposition.range(of: "filename=") {
            var name = String(disposition[range.upperBound...])
            if let semicolon = name.firstIndex(of: ";") {
                name = String(name[..<semicolon])
            }
            name = name.trimmingCharacters(in: CharacterSet(charactersIn: "\"; "))
            if !name.isEmpty { return name }
        }
        return fallback
    }

    private static func looksLikeImage(_ data: Data) -> Bool {
        if data.starts(with: [0xFF, 0xD8, 0xFF]) { return true }
        if data.starts(with: [0x89, 0x50, 0x4E, 0x47]) { return true }
        if data.count > 12, String(data: data.subdata(in: 8..<12), encoding: .ascii) == "WEBP" { return true }
        if data.count > 12, String(data: data.subdata(in: 4..<8), encoding: .ascii) == "ftyp" { return true }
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
