import Foundation
import UIKit

final class PhotoStore {
    private let folder: URL

    init(folder: URL? = nil) {
        if let folder {
            self.folder = folder
        } else {
            let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.folder = root.appendingPathComponent("student-photos", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: self.folder, withIntermediateDirectories: true)
    }

    func url(for fileName: String?) -> URL? {
        guard let fileName, !fileName.isEmpty else { return nil }
        let url = folder.appendingPathComponent(fileName)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    func image(for fileName: String?) -> UIImage? {
        guard let url = url(for: fileName) else { return nil }
        return UIImage(contentsOfFile: url.path)
    }

    func save(data: Data, studentId: String) -> String? {
        let fileName = "\(studentId).jpg"
        let url = folder.appendingPathComponent(fileName)
        do {
            try data.write(to: url, options: .atomic)
            return fileName
        } catch {
            return nil
        }
    }

    func delete(fileName: String?) {
        guard let fileName else { return }
        try? FileManager.default.removeItem(at: folder.appendingPathComponent(fileName))
    }
}

enum PhotoFileName {
    static let defaultRule = "{學號}.jpg"

    static func expectedName(rule: String, student: Student) -> String {
        var name = rule
        let replacements = [
            "{學號}": student.studentNumber,
            "{班別}": student.className,
            "{中文姓名}": student.chineseName,
            "{英文姓名}": student.englishName,
            "{卡號}": student.cardNumber,
        ]
        for (token, value) in replacements {
            name = name.replacingOccurrences(of: token, with: value)
        }
        return name
    }
}
