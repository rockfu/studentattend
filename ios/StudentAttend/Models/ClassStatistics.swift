import Foundation

struct ClassAttendanceStat: Equatable, Identifiable {
    var id: String { className }
    let className: String
    let present: Int
    let absent: Int
    let total: Int
}

struct GradeAttendanceStat: Equatable, Identifiable {
    var id: String { title }
    let title: String
    let sortKey: Int
    let classes: [ClassAttendanceStat]
}

struct SchoolAttendanceStat: Equatable {
    let grades: [GradeAttendanceStat]
    let present: Int
    let absent: Int
    let total: Int
}

enum ClassStatistics {
    static func build(students: [Student], arrivedIds: Set<String>) -> SchoolAttendanceStat {
        let grouped = Dictionary(grouping: students, by: \.className)
        var grades: [Int: [ClassAttendanceStat]] = [:]
        var other: [ClassAttendanceStat] = []

        for className in grouped.keys.sorted() {
            let members = grouped[className] ?? []
            let present = members.filter { arrivedIds.contains($0.id) }.count
            let stat = ClassAttendanceStat(
                className: className,
                present: present,
                absent: members.count - present,
                total: members.count
            )
            if let grade = gradeNumber(from: className) {
                grades[grade, default: []].append(stat)
            } else {
                other.append(stat)
            }
        }

        var result = grades.keys.sorted().map { grade in
            GradeAttendanceStat(
                title: "\(grade)年級",
                sortKey: grade,
                classes: (grades[grade] ?? []).sorted { $0.className < $1.className }
            )
        }
        if !other.isEmpty {
            result.append(GradeAttendanceStat(title: "其他", sortKey: 999, classes: other.sorted { $0.className < $1.className }))
        }

        let present = students.filter { arrivedIds.contains($0.id) }.count
        return SchoolAttendanceStat(
            grades: result,
            present: present,
            absent: students.count - present,
            total: students.count
        )
    }

    static func gradeNumber(from className: String) -> Int? {
        let digits = className.prefix { $0.isNumber }
        guard !digits.isEmpty else { return nil }
        return Int(digits)
    }
}
