import Foundation

struct Student: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let studentNumber: String
    let chineseName: String
    let englishName: String
    let className: String
    let cardNumber: String
}

struct SampleRoster: Codable, Equatable {
    let schoolName: String
    let students: [Student]
}
