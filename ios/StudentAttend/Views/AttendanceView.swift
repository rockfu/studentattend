import SwiftUI
import UIKit

struct AttendanceView: View {
    @StateObject private var viewModel = AttendanceViewModel()
    @State private var testFieldFocused = false
    @State private var homePage = 0

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                TabView(selection: $homePage) {
                    tapPage(proxy: proxy)
                        .tag(0)
                    swipeStatisticsPage
                        .tag(1)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .accessibilityIdentifier("home-pager")

                HIDCaptureField(isActive: viewModel.hidCaptureActive && !testFieldFocused) { card in
                    homePage = 0
                    viewModel.submitRawCard(card)
                }
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)

                if viewModel.staffGate == .pin {
                    StaffPinView(
                        pin: $viewModel.pinInput,
                        errorMessage: viewModel.pinError,
                        onSubmit: viewModel.submitStaffPin,
                        onCancel: viewModel.cancelStaffPin
                    )
                }
            }
        }
        .onChange(of: viewModel.display) { _, display in
            if case .idle = display { return }
            homePage = 0
        }
        .fullScreenCover(isPresented: Binding(
            get: { viewModel.staffGate == .settings },
            set: { presented in
                if !presented {
                    viewModel.lockStaffSettings()
                }
            }
        )) {
            StaffSettingsView(viewModel: viewModel)
        }
    }

    private func tapPage(proxy: GeometryProxy) -> some View {
        let photoSize = min(proxy.size.width, proxy.size.height) * 0.38
        return ZStack {
            backgroundColor.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                Spacer(minLength: 12)
                mainContent(photoSize: photoSize)
                Spacer(minLength: 12)
                testEntryBar
                statsBar
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            .padding(.bottom, 12)
        }
        .accessibilityIdentifier("tap-page")
    }

    private var swipeStatisticsPage: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
                .padding(.horizontal, 28)
                .padding(.top, 20)
            Text("今日統計")
                .font(.title2.weight(.bold))
                .padding(.horizontal, 28)
            ClassStatisticsView(viewModel: viewModel, tracksStaffActivity: false)
        }
        .background(Color(red: 0.93, green: 0.96, blue: 0.98).ignoresSafeArea())
        .accessibilityIdentifier("swipe-statistics-page")
    }

    private var header: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            HStack(alignment: .firstTextBaseline) {
                Text(viewModel.schoolName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("staff-settings-entry")
                    .onLongPressGesture(minimumDuration: 1.2) {
                        viewModel.openStaffPin()
                    }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(Self.hongKongDate.string(from: context.date))
                        .font(.title3.weight(.semibold))
                    Text(Self.hongKongTime.string(from: context.date))
                        .font(.title2.monospacedDigit().weight(.semibold))
                }
                .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private func mainContent(photoSize: CGFloat) -> some View {
        switch viewModel.display {
        case .idle:
            idlePrompt
        case .success(let student, _):
            studentResult(student: student, photoSize: photoSize, caption: "簽到成功", captionColor: .white)
        case .duplicate(let student, let firstTappedAt):
            studentResult(
                student: student,
                photoSize: photoSize,
                caption: "已簽到  \(firstTappedAt.formatted(date: .omitted, time: .shortened))",
                captionColor: Color(red: 0.35, green: 0.25, blue: 0.02)
            )
        case .unknown(let cardNumber):
            unknownResult(cardNumber: cardNumber)
        case .invalid(let message):
            unknownResult(cardNumber: message, title: "未能讀取")
        }
    }

    private var idlePrompt: some View {
        VStack(spacing: 18) {
            Image(systemName: "wave.3.right.circle.fill")
                .font(.system(size: 92))
                .foregroundStyle(Color(red: 0.16, green: 0.42, blue: 0.70))
            Text("請拍卡")
                .font(.system(size: 72, weight: .bold, design: .rounded))
                .foregroundStyle(Color(red: 0.12, green: 0.18, blue: 0.28))
            Text("將學生證靠近讀卡器")
                .font(.title2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func studentResult(student: Student, photoSize: CGFloat, caption: String, captionColor: Color) -> some View {
        VStack(spacing: 18) {
            StudentPhotoPlaceholder(student: student, size: photoSize, photo: viewModel.photoImage(for: student))
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(borderColor, lineWidth: 10)
                )
            Text(student.className)
                .font(.system(size: 36, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
            Text(student.chineseName)
                .font(.system(size: 64, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text(student.englishName)
                .font(.system(size: 32, weight: .medium))
                .foregroundStyle(.secondary)
            Text(caption)
                .font(.title2.weight(.semibold))
                .foregroundStyle(captionColor)
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .background(borderColor.opacity(0.9), in: Capsule())
        }
        .frame(maxWidth: .infinity)
    }

    private func unknownResult(cardNumber: String, title: String = "未登記卡") -> some View {
        VStack(spacing: 18) {
            Image(systemName: "xmark.octagon.fill")
                .font(.system(size: 88))
                .foregroundStyle(.white)
            Text(title)
                .font(.system(size: 56, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text(cardNumber)
                .font(.system(size: 36, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.95))
        }
        .frame(maxWidth: .infinity)
    }

    private var testEntryBar: some View {
        HStack(spacing: 12) {
            Text("測試卡號")
                .font(.headline)
                .foregroundStyle(testLabelColor)
            TestCardField(
                text: $viewModel.testCardNumber,
                onFocusChange: { focused in
                    testFieldFocused = focused
                    viewModel.isTestFieldFocused = focused
                },
                onSubmit: {
                    viewModel.submitTestField()
                    testFieldFocused = false
                }
            )
            .frame(height: 48)
            Button("送出") {
                viewModel.submitTestField()
                testFieldFocused = false
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(viewModel.testCardNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityIdentifier("submit-test-card")
        }
        .padding(.bottom, 12)
    }

    private var statsBar: some View {
        HStack(alignment: .center) {
            Text("今日到校")
                .font(.system(size: 34, weight: .semibold, design: .rounded))
            Spacer()
            Text("\(viewModel.arrivedCount) / \(viewModel.rosterCount)")
                .font(.system(size: 68, weight: .bold, design: .rounded).monospacedDigit())
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 28)
        .padding(.vertical, 18)
        .background(Color(red: 0.12, green: 0.18, blue: 0.28), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("今日到校 \(viewModel.arrivedCount) / \(viewModel.rosterCount)")
    }

    private static let hongKongDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_Hant_HK")
        formatter.dateFormat = "yyyy年M月d日 EEEE"
        return formatter
    }()

    private static let hongKongTime: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_Hant_HK")
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    private var backgroundColor: Color {
        switch viewModel.display {
        case .idle, .success:
            return Color(red: 0.93, green: 0.96, blue: 0.98)
        case .duplicate:
            return Color(red: 0.98, green: 0.90, blue: 0.45)
        case .unknown, .invalid:
            return Color(red: 0.72, green: 0.16, blue: 0.18)
        }
    }

    private var testLabelColor: Color {
        switch viewModel.display {
        case .unknown, .invalid:
            return .white
        default:
            return .secondary
        }
    }

    private var borderColor: Color {
        switch viewModel.display {
        case .success:
            return Color(red: 0.18, green: 0.62, blue: 0.32)
        case .duplicate:
            return Color(red: 0.86, green: 0.64, blue: 0.08)
        case .unknown, .invalid:
            return Color(red: 0.72, green: 0.16, blue: 0.18)
        case .idle:
            return .clear
        }
    }
}

#Preview {
    AttendanceView()
}
