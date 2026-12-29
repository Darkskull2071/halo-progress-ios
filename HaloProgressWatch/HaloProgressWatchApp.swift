import SwiftUI

@main
struct HaloProgressWatchApp: App {
    init() {
        WatchSessionManager.shared.activate()
    }
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
