import SwiftUI

struct StudentPhotoPlaceholder: View {
    let student: Student
    var size: CGFloat = 280
    var photo: UIImage? = nil

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(placeholderColor.gradient)
            if let photo {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "person.crop.square.fill")
                        .font(.system(size: size * 0.38))
                        .foregroundStyle(.white.opacity(0.92))
                    Text(initials)
                        .font(.system(size: size * 0.12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel(photo == nil ? "學生相片預留位置" : "學生相片")
    }

    private var initials: String {
        let parts = student.englishName.split(separator: " ")
        let letters = parts.prefix(2).compactMap { $0.first }
        if letters.isEmpty {
            return String(student.chineseName.prefix(1))
        }
        return String(letters)
    }

    private var placeholderColor: Color {
        let palette: [Color] = [
            Color(red: 0.18, green: 0.42, blue: 0.72),
            Color(red: 0.16, green: 0.52, blue: 0.46),
            Color(red: 0.55, green: 0.32, blue: 0.62),
            Color(red: 0.72, green: 0.38, blue: 0.22),
            Color(red: 0.28, green: 0.36, blue: 0.58)
        ]
        let index = abs(student.id.hashValue) % palette.count
        return palette[index]
    }
}
