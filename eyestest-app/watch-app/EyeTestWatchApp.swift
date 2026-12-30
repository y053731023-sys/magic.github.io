import SwiftUI

@main
struct EyeTestWatchApp: App {
    @StateObject private var sessionManager = WatchSessionManager()

    var body: some Scene {
        WindowGroup {
            StealthClockView()
                .environmentObject(sessionManager)
        }
    }
}
