import Foundation

enum CsvImportMode: String, CaseIterable, Identifiable {
    case replace
    case upsert
    case cardsOnly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .replace: return "全校替換"
        case .upsert: return "新增／更新"
        case .cardsOnly: return "只更新卡號"
        }
    }
}

struct CsvPreviewRow: Identifiable, Equatable {
    let id: Int
    let lineNumber: Int
    let studentNumber: String
    let chineseName: String
    let englishName: String
    let className: String
    let rawCard: String
    let normalizedCard: String?
    let errors: [String]

    var isValid: Bool { errors.isEmpty }
}

struct CsvPreview: Equatable {
    let rows: [CsvPreviewRow]
    var validRows: [CsvPreviewRow] { rows.filter(\.isValid) }
    var errorRows: [CsvPreviewRow] { rows.filter { !$0.isValid } }
}

enum RosterCSV {
    static func parse(_ text: String, existing: [Student], mode: CsvImportMode) -> CsvPreview {
        let lines = text
            .replacingOccurrences(of: "\u{feff}", with: "")
            .split(whereSeparator: \.isNewline)
            .map(String.init)
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard let headerLine = lines.first else {
            return CsvPreview(rows: [
                CsvPreviewRow(id: 0, lineNumber: 1, studentNumber: "", chineseName: "", englishName: "", className: "", rawCard: "", normalizedCard: nil, errors: ["CSV 是空的"])
            ])
        }

        let headers = split(headerLine).map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        let index = columnIndex(headers)
        var seenCards: [String: Int] = [:]
        var seenNumbers: [String: Int] = [:]
        var rows: [CsvPreviewRow] = []

        for (offset, line) in lines.dropFirst().enumerated() {
            let lineNumber = offset + 2
            let cols = split(line)
            func value(_ key: String) -> String {
                guard let i = index[key], i < cols.count else { return "" }
                return cols[i].trimmingCharacters(in: .whitespacesAndNewlines)
            }

            let studentNumber = value("studentNumber")
            let chineseName = value("chineseName")
            let englishName = value("englishName")
            let className = value("className")
            let rawCard = value("cardNumber")
            var errors: [String] = []

            if mode != .cardsOnly {
                if chineseName.isEmpty { errors.append("缺少中文姓名") }
                if className.isEmpty { errors.append("缺少班別") }
                if studentNumber.isEmpty { errors.append("缺少學號") }
            } else if studentNumber.isEmpty {
                errors.append("缺少學號")
            }
            if rawCard.isEmpty { errors.append("缺少卡號") }

            let normalized = CardNumber.normalize(rawCard)
            if !rawCard.isEmpty && normalized == nil {
                errors.append("卡號格式不對")
            }

            if let normalized {
                if let first = seenCards[normalized] {
                    errors.append("CSV 內重複卡號（第 \(first) 行）")
                } else {
                    seenCards[normalized] = lineNumber
                }
            }
            if !studentNumber.isEmpty {
                if let first = seenNumbers[studentNumber] {
                    errors.append("CSV 內重複學號（第 \(first) 行）")
                } else {
                    seenNumbers[studentNumber] = lineNumber
                }
            }

            if mode == .cardsOnly, !studentNumber.isEmpty,
               existing.contains(where: { $0.studentNumber == studentNumber }) == false {
                errors.append("找不到這個學號")
            }

            if mode != .replace, let normalized {
                let owner = existing.first { CardNumber.normalize($0.cardNumber) == normalized }
                if let owner, owner.studentNumber != studentNumber {
                    errors.append("卡號已屬於 \(owner.chineseName)")
                }
            }

            rows.append(
                CsvPreviewRow(
                    id: lineNumber,
                    lineNumber: lineNumber,
                    studentNumber: studentNumber,
                    chineseName: chineseName,
                    englishName: englishName,
                    className: className,
                    rawCard: rawCard,
                    normalizedCard: normalized,
                    errors: errors
                )
            )
        }

        if rows.isEmpty {
            rows.append(CsvPreviewRow(id: 0, lineNumber: 1, studentNumber: "", chineseName: "", englishName: "", className: "", rawCard: "", normalizedCard: nil, errors: ["沒有學生資料列"]))
        }
        return CsvPreview(rows: rows)
    }

    static func apply(_ preview: CsvPreview, to roster: SampleRoster, mode: CsvImportMode) -> SampleRoster {
        let valid = preview.validRows
        switch mode {
        case .replace:
            let students = valid.enumerated().map { index, row in
                Student(
                    id: "S\(String(format: "%03d", index + 1))",
                    studentNumber: row.studentNumber,
                    chineseName: row.chineseName,
                    englishName: row.englishName,
                    className: row.className,
                    cardNumber: row.normalizedCard ?? row.rawCard
                )
            }
            return SampleRoster(schoolName: roster.schoolName, students: students)
        case .upsert:
            var students = roster.students
            for row in valid {
                if let idx = students.firstIndex(where: { $0.studentNumber == row.studentNumber }) {
                    students[idx].chineseName = row.chineseName
                    students[idx].englishName = row.englishName
                    students[idx].className = row.className
                    students[idx].cardNumber = row.normalizedCard ?? row.rawCard
                } else {
                    students.append(
                        Student(
                            id: UUID().uuidString,
                            studentNumber: row.studentNumber,
                            chineseName: row.chineseName,
                            englishName: row.englishName,
                            className: row.className,
                            cardNumber: row.normalizedCard ?? row.rawCard
                        )
                    )
                }
            }
            return SampleRoster(schoolName: roster.schoolName, students: students)
        case .cardsOnly:
            var students = roster.students
            for row in valid {
                if let idx = students.firstIndex(where: { $0.studentNumber == row.studentNumber }) {
                    students[idx].cardNumber = row.normalizedCard ?? row.rawCard
                }
            }
            return SampleRoster(schoolName: roster.schoolName, students: students)
        }
    }

    static func rosterCSV(_ students: [Student]) -> String {
        var lines = ["學號,中文姓名,英文姓名,班別,卡號"]
        for student in students {
            lines.append([
                escape(student.studentNumber),
                escape(student.chineseName),
                escape(student.englishName),
                escape(student.className),
                escape(student.cardNumber),
            ].joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    static func attendanceCSV(students: [Student], records: [TapRecord]) -> String {
        let byId = Dictionary(uniqueKeysWithValues: students.map { ($0.id, $0) })
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_Hant_HK")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        var lines = ["時間,卡號,學號,中文姓名,英文姓名,班別,結果"]
        for record in records {
            let student = record.studentId.flatMap { byId[$0] }
            let outcome: String
            switch record.outcome {
            case .success: outcome = "成功"
            case .duplicate: outcome = "重複"
            case .unknown: outcome = "未登記"
            }
            lines.append([
                escape(formatter.string(from: record.timestamp)),
                escape(record.cardNumber),
                escape(student?.studentNumber ?? ""),
                escape(student?.chineseName ?? ""),
                escape(student?.englishName ?? ""),
                escape(student?.className ?? ""),
                escape(outcome),
            ].joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    static func fileName(prefix: String, now: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd_HHmm"
        return "\(prefix)_\(formatter.string(from: now)).csv"
    }

    private static func columnIndex(_ headers: [String]) -> [String: Int] {
        var map: [String: Int] = [:]
        for (index, header) in headers.enumerated() {
            switch header {
            case "學號", "studentnumber", "student_number", "student no", "studentno":
                map["studentNumber"] = index
            case "中文姓名", "中文名", "chinesename", "chinese_name", "name":
                map["chineseName"] = index
            case "英文姓名", "英文名", "englishname", "english_name":
                map["englishName"] = index
            case "班別", "班", "classname", "class_name", "class":
                map["className"] = index
            case "卡號", "cardnumber", "card_number", "card":
                map["cardNumber"] = index
            default:
                break
            }
        }
        return map
    }

    private static func split(_ line: String) -> [String] {
        var result: [String] = []
        var current = ""
        var inQuotes = false
        for character in line {
            if character == "\"" {
                inQuotes.toggle()
            } else if character == ",", !inQuotes {
                result.append(current)
                current = ""
            } else {
                current.append(character)
            }
        }
        result.append(current)
        return result
    }

    private static func escape(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return value
    }
}
