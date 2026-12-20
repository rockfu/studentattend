import SwiftUI

@main
struct StudentAttendApp: App {
    var body: some Scene {
        WindowGroup {
            AttendanceView()
                .preferredColorScheme(.light)
                .statusBarHidden(true)
                .persistentSystemOverlays(.hidden)
        }
    }
}
