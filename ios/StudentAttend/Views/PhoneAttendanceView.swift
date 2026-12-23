import SwiftUI
import UIKit

struct RootAttendanceView: View {
    var body: some View {
        if UIDevice.current.userInterfaceIdiom == .phone {
            PhoneAttendanceView()
        } else {
            AttendanceView()
        }
    }
}

struct PhoneAttendanceView: View {
    @StateObject private var viewModel = AttendanceViewModel()
    @State private var unlocked = false

    var body: some View {
        Group {
            if viewModel.staffGate == .settings {
                StaffSettingsView(viewModel: viewModel)
            } else if unlocked {
                PhoneClassListView(viewModel: viewModel) {
                    unlocked = false
                    viewModel.lockStaffSettings()
                }
            } else {
                StaffPinView(
                    pin: $viewModel.pinInput,
                    errorMessage: viewModel.pinError,
                    onSubmit: {
                        viewModel.submitStaffPin()
                        if viewModel.staffGate == .settings {
                            viewModel.lockStaffSettings()
                            unlocked = true
                        }
                    },
                    onCancel: {
                        viewModel.pinInput = ""
                        viewModel.pinError = nil
                    }
                )
            }
        }
        .onAppear {
            if viewModel.staffGate == .locked {
                viewModel.openStaffPin()
            }
        }
    }
}

struct PhoneClassListView: View {
    @ObservedObject var viewModel: AttendanceViewModel
    let onLock: () -> Void

    var body: some View {
        NavigationStack {
            List {
                ForEach(classNames, id: \.self) { className in
                    NavigationLink {
                        PhoneClassRosterView(viewModel: viewModel, className: className)
                    } label: {
                        HStack {
                            Text(className)
                                .font(.title3.weight(.semibold))
                            Spacer()
                            Text("\(presentCount(in: className)) / \(students(in: className).count)")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("phone-class-\(className)")
                }
            }
            .navigationTitle("選擇班別")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("上鎖", action: onLock)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("設定") {
                        viewModel.openStaffSettings()
                    }
                    .accessibilityIdentifier("phone-open-settings")
                }
            }
        }
        .accessibilityIdentifier("phone-class-list")
    }

    private var classNames: [String] {
        Array(Set(viewModel.students.map(\.className))).sorted()
    }

    private func students(in className: String) -> [Student] {
        viewModel.students.filter { $0.className == className }
    }

    private func presentCount(in className: String) -> Int {
        let arrived = viewModel.arrivedStudentIds()
        return students(in: className).filter { arrived.contains($0.id) }.count
    }
}

struct PhoneClassRosterView: View {
    @ObservedObject var viewModel: AttendanceViewModel
    let className: String
    @State private var pendingCancel: Student?

    var body: some View {
        List(students) { student in
            Button {
                if viewModel.isPresentToday(student) {
                    pendingCancel = student
                } else {
                    viewModel.markPresent(student)
                }
            } label: {
                HStack(spacing: 14) {
                    StudentPhotoPlaceholder(student: student, size: 64, photo: viewModel.photoImage(for: student))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(student.chineseName)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.primary)
                        Text(student.englishName)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(viewModel.isPresentToday(student) ? "已到" : "未到")
                        .font(.headline)
                        .foregroundStyle(viewModel.isPresentToday(student) ? Color(red: 0.16, green: 0.55, blue: 0.32) : .secondary)
                }
                .padding(.vertical, 4)
            }
            .accessibilityIdentifier("phone-student-\(student.studentNumber)")
        }
        .navigationTitle(className)
        .accessibilityIdentifier("phone-class-roster")
        .confirmationDialog(
            "取消簽到？",
            isPresented: Binding(
                get: { pendingCancel != nil },
                set: { if !$0 { pendingCancel = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("取消簽到", role: .destructive) {
                if let pendingCancel {
                    viewModel.cancelAttendance(pendingCancel)
                }
                pendingCancel = nil
            }
            Button("保留", role: .cancel) {
                pendingCancel = nil
            }
        } message: {
            Text(pendingCancel.map { "\($0.chineseName) 已標記到校，可以取消今次簽到。" } ?? "")
        }
    }

    private var students: [Student] {
        viewModel.students
            .filter { $0.className == className }
            .sorted { $0.studentNumber < $1.studentNumber }
    }
}
