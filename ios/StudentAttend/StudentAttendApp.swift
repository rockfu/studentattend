import SwiftUI

@main
struct StudentAttendApp: App {
    var body: some Scene {
        WindowGroup {
            RootAttendanceView()
                .preferredColorScheme(.light)
                .statusBarHidden(true)
                .persistentSystemOverlays(.hidden)
        }
    }
}
