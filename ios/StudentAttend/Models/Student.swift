import Foundation

struct Student: Codable, Identifiable, Equatable, Hashable {
    var id: String
    var studentNumber: String
    var chineseName: String
    var englishName: String
    var className: String
    var cardNumber: String
    var photoFileName: String? = nil
}

struct SampleRoster: Codable, Equatable {
    var schoolName: String
    var students: [Student]
}
