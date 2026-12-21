import SwiftUI

struct StaffPinView: View {
    @Binding var pin: String
    var errorMessage: String?
    var onSubmit: () -> Void
    var onCancel: () -> Void

    private let keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "取消", "0", "確認"]

    var body: some View {
        ZStack {
            Color(red: 0.12, green: 0.18, blue: 0.28).ignoresSafeArea()
            VStack(spacing: 28) {
                Text("職員設定")
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("請輸入職員 PIN")
                    .font(.title2)
                    .foregroundStyle(.white.opacity(0.8))
                    .accessibilityIdentifier("staff-pin-prompt")

                HStack(spacing: 16) {
                    ForEach(0..<max(4, pin.count), id: \.self) { index in
                        Circle()
                            .fill(index < pin.count ? Color.white : Color.white.opacity(0.25))
                            .frame(width: 22, height: 22)
                    }
                }
                .accessibilityLabel("已輸入 \(pin.count) 位")

                if let errorMessage {
                    Text(errorMessage)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color(red: 1, green: 0.75, blue: 0.75))
                }

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 3), spacing: 16) {
                    ForEach(keys, id: \.self) { key in
                        Button {
                            tap(key)
                        } label: {
                            Text(key)
                                .font(.system(size: key.count > 1 ? 24 : 36, weight: .semibold, design: .rounded))
                                .frame(maxWidth: .infinity, minHeight: 72)
                                .background(Color.white.opacity(key == "確認" ? 0.28 : 0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .foregroundStyle(.white)
                        }
                        .accessibilityIdentifier(keyIdentifier(key))
                    }
                }
                .frame(maxWidth: 420)
            }
            .padding(36)
        }
    }

    private func tap(_ key: String) {
        switch key {
        case "取消":
            onCancel()
        case "確認":
            onSubmit()
        default:
            if pin.count < 8 {
                pin.append(key)
            }
        }
    }

    private func keyIdentifier(_ key: String) -> String {
        switch key {
        case "取消": return "staff-pin-cancel"
        case "確認": return "staff-pin-confirm"
        default: return "staff-pin-\(key)"
        }
    }
}
