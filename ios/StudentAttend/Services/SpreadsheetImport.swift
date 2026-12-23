import Foundation
import UniformTypeIdentifiers

enum SpreadsheetImportError: LocalizedError {
    case unreadable
    case oldExcel
    case empty

    var errorDescription: String? {
        switch self {
        case .unreadable: return "未能讀取這個檔案"
        case .oldExcel: return "請將 Excel 另存為 .xlsx 或 .csv"
        case .empty: return "檔案沒有學生資料"
        }
    }
}

enum SpreadsheetImport {
    static var rosterTypes: [UTType] {
        var types: [UTType] = [.commaSeparatedText, .spreadsheet]
        for ext in ["csv", "xlsx", "xls"] {
            if let type = UTType(filenameExtension: ext) {
                types.append(type)
            }
        }
        return types
    }

    static var zipTypes: [UTType] {
        var types: [UTType] = [.zip]
        if let type = UTType(filenameExtension: "zip") {
            types.append(type)
        }
        return types
    }

    static func csvText(from url: URL) throws -> String {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: url)
        let ext = url.pathExtension.lowercased()
        if ext == "xls" {
            throw SpreadsheetImportError.oldExcel
        }
        if ext == "xlsx" || looksLikeZip(data) && ext != "csv" {
            return try csvFromXLSX(data)
        }
        guard let text = decodeText(data), !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SpreadsheetImportError.unreadable
        }
        return text
    }

    static func photoFiles(fromZip url: URL) throws -> [(name: String, data: Data)] {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        return try photoFiles(fromZip: try Data(contentsOf: url))
    }

    static func photoFiles(fromZip data: Data) throws -> [(name: String, data: Data)] {
        let entries = try ZipArchive.entries(in: data)
        let imageExtensions = Set(["jpg", "jpeg", "png", "heic", "webp"])
        return entries.compactMap { entry in
            let fileName = (entry.name as NSString).lastPathComponent
            let ext = (fileName as NSString).pathExtension.lowercased()
            guard imageExtensions.contains(ext), !fileName.hasPrefix(".") else { return nil }
            return (fileName, entry.data)
        }
    }

    static func looksLikeZip(_ data: Data) -> Bool {
        data.starts(with: [0x50, 0x4B, 0x03, 0x04]) || data.starts(with: [0x50, 0x4B, 0x05, 0x06])
    }

    static func csvFromXLSX(_ data: Data) throws -> String {
        let entries = try ZipArchive.entries(in: data)
        let shared = entries.first { $0.name.lowercased().hasSuffix("sharedstrings.xml") }?.data
        let sheet = entries.first {
            let name = $0.name.lowercased()
            return name.contains("xl/worksheets/sheet") && name.hasSuffix(".xml")
        }?.data
        guard let sheet else { throw SpreadsheetImportError.empty }
        let strings = shared.map(SharedStringsParser.parse) ?? []
        let rows = SheetParser.parse(sheet, sharedStrings: strings)
        guard !rows.isEmpty else { throw SpreadsheetImportError.empty }
        return rows.map { row in
            row.map(escapeCSV).joined(separator: ",")
        }.joined(separator: "\n") + "\n"
    }

    private static func decodeText(_ data: Data) -> String? {
        if data.starts(with: [0xEF, 0xBB, 0xBF]) {
            return String(data: data.dropFirst(3), encoding: .utf8)
        }
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]) {
            return String(data: data, encoding: .utf16)
        }
        return String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .utf16)
            ?? String(data: data, encoding: .ascii)
    }

    private static func escapeCSV(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return value
    }
}

private enum SharedStringsParser {
    static func parse(_ data: Data) -> [String] {
        let parser = XMLParser(data: data)
        let delegate = Delegate()
        parser.delegate = delegate
        parser.parse()
        return delegate.strings
    }

    final class Delegate: NSObject, XMLParserDelegate {
        var strings: [String] = []
        private var current = ""
        private var inText = false
        private var inItem = false

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
            if elementName == "si" {
                inItem = true
                current = ""
            } else if elementName == "t" {
                inText = true
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            if inText { current += string }
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
            if elementName == "t" {
                inText = false
            } else if elementName == "si" {
                strings.append(current)
                inItem = false
            }
        }
    }
}

private enum SheetParser {
    static func parse(_ data: Data, sharedStrings: [String]) -> [[String]] {
        let parser = XMLParser(data: data)
        let delegate = Delegate(sharedStrings: sharedStrings)
        parser.delegate = delegate
        parser.parse()
        return delegate.rows
    }

    final class Delegate: NSObject, XMLParserDelegate {
        let sharedStrings: [String]
        var rows: [[String]] = []
        private var currentRow: [Int: String] = [:]
        private var currentColumn = 0
        private var currentType = ""
        private var currentValue = ""
        private var inValue = false
        private var inInline = false
        private var maxColumn = 0

        init(sharedStrings: [String]) {
            self.sharedStrings = sharedStrings
        }

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
            if elementName == "row" {
                currentRow = [:]
            } else if elementName == "c" {
                currentType = attributeDict["t"] ?? ""
                currentValue = ""
                currentColumn = Self.columnIndex(attributeDict["r"] ?? "")
                maxColumn = max(maxColumn, currentColumn)
            } else if elementName == "v" {
                inValue = true
            } else if elementName == "t" {
                inInline = true
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            if inValue || inInline {
                currentValue += string
            }
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
            if elementName == "v" {
                inValue = false
            } else if elementName == "t" {
                inInline = false
            } else if elementName == "c" {
                currentRow[currentColumn] = resolvedValue()
            } else if elementName == "row" {
                let width = max(maxColumn + 1, (currentRow.keys.max() ?? -1) + 1)
                let values = (0..<width).map { currentRow[$0] ?? "" }
                if values.contains(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
                    rows.append(values)
                }
            }
        }

        private func resolvedValue() -> String {
            let raw = currentValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if currentType == "s", let index = Int(raw), sharedStrings.indices.contains(index) {
                return sharedStrings[index]
            }
            if currentType == "inlineStr" || currentType == "str" {
                return raw
            }
            if let number = Double(raw), number.rounded() == number, abs(number) < 1_000_000_000_000 {
                return String(Int64(number))
            }
            return raw
        }

        private static func columnIndex(_ cellRef: String) -> Int {
            let letters = cellRef.prefix { $0.isLetter }
            var index = 0
            for character in letters.uppercased() {
                guard let value = character.asciiValue else { continue }
                index = index * 26 + Int(value - 64)
            }
            return max(index - 1, 0)
        }
    }
}
