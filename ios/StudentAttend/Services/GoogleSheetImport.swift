import Foundation

enum GoogleSheetImportError: LocalizedError {
    case invalidLink
    case privateSheet
    case empty
    case unreadable

    var errorDescription: String? {
        switch self {
        case .invalidLink: return "請貼上 Google Sheet 連結"
        case .privateSheet: return "未能讀取這個 Google Sheet。請把試算表設為知道連結的人可檢視，或改用 Excel／CSV 檔。"
        case .empty: return "這個 Google Sheet 沒有學生資料"
        case .unreadable: return "未能下載 Google Sheet"
        }
    }
}

enum GoogleSheetImport {
    static func csvText(from link: String) async throws -> String {
        let trimmed = extractURL(from: link)
        guard let exportURL = exportURL(from: trimmed) else {
            throw GoogleSheetImportError.invalidLink
        }
        var request = URLRequest(url: exportURL)
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 30
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw GoogleSheetImportError.unreadable
        }
        if isPrivateResponse(http: http, data: data) {
            throw GoogleSheetImportError.privateSheet
        }
        guard (200..<300).contains(http.statusCode) else {
            throw GoogleSheetImportError.unreadable
        }
        guard let text = decodeText(data)?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            throw GoogleSheetImportError.empty
        }
        if looksLikeHTML(data) {
            throw GoogleSheetImportError.privateSheet
        }
        return text
    }

    static func spreadsheetId(in link: String) -> String? {
        firstMatch(#"\/spreadsheets\/d\/e\/([a-zA-Z0-9_-]+)"#, in: link)
            ?? firstMatch(#"\/spreadsheets\/d\/([a-zA-Z0-9_-]+)"#, in: link)
    }

    static func exportURL(from link: String) -> URL? {
        let trimmed = extractURL(from: link)
        if let publishedId = firstMatch(#"\/spreadsheets\/d\/e\/([a-zA-Z0-9_-]+)"#, in: trimmed) {
            var components = URLComponents(string: "https://docs.google.com/spreadsheets/d/e/\(publishedId)/pub")
            var items = [URLQueryItem(name: "output", value: "csv")]
            if let gid = gid(in: trimmed) {
                items.append(URLQueryItem(name: "gid", value: gid))
                items.append(URLQueryItem(name: "single", value: "true"))
            }
            components?.queryItems = items
            return components?.url
        }
        guard let sheetId = firstMatch(#"\/spreadsheets\/d\/([a-zA-Z0-9_-]+)"#, in: trimmed) else {
            return nil
        }
        var components = URLComponents(string: "https://docs.google.com/spreadsheets/d/\(sheetId)/export")
        var items = [URLQueryItem(name: "format", value: "csv")]
        if let gid = gid(in: trimmed) {
            items.append(URLQueryItem(name: "gid", value: gid))
        }
        components?.queryItems = items
        return components?.url
    }

    static func gid(in link: String) -> String? {
        firstMatch(#"[?&#]gid=([0-9]+)"#, in: link)
    }

    static func extractURL(from text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let match = firstMatch(#"(https?:\/\/[^\s]+)"#, in: trimmed) {
            return match.trimmingCharacters(in: CharacterSet(charactersIn: ".,);]>\"'"))
        }
        return trimmed
    }

    private static func isPrivateResponse(http: HTTPURLResponse, data: Data) -> Bool {
        if let finalURL = http.url?.absoluteString.lowercased(),
           finalURL.contains("accounts.google.com") || finalURL.contains("servicelogin") {
            return true
        }
        let mime = http.value(forHTTPHeaderField: "Content-Type")?.lowercased() ?? ""
        if mime.contains("text/html") || looksLikeHTML(data) {
            let html = String(data: data, encoding: .utf8) ?? ""
            return html.localizedCaseInsensitiveContains("accounts.google.com")
                || html.localizedCaseInsensitiveContains("Sign in")
                || html.localizedCaseInsensitiveContains("ServiceLogin")
                || html.localizedCaseInsensitiveContains("request access")
                || html.contains("要求存取權")
        }
        return http.statusCode == 401 || http.statusCode == 403
    }

    private static func looksLikeHTML(_ data: Data) -> Bool {
        let prefix = String(data: data.prefix(64), encoding: .utf8)?.lowercased() ?? ""
        return prefix.contains("<html") || prefix.contains("<!doctype html")
    }

    private static func decodeText(_ data: Data) -> String? {
        if let text = String(data: data, encoding: .utf8) { return text }
        if let text = String(data: data, encoding: .utf16) { return text }
        return String(data: data, encoding: .isoLatin1)
    }

    private static func firstMatch(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: range), match.numberOfRanges >= 2,
              let idRange = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[idRange])
    }
}
