import SwiftUI

@main
struct HaloProgressApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .preferredColorScheme(model.settings.darkMode == "dark" ? .dark : (model.settings.darkMode == "light" ? .light : nil))
                .task {
                    WatchSyncManager.shared.activate()
                    model.ring.prepareOnLaunch()
                    _ = await NotificationManager.shared.requestAuthorization()
                    if let log = model.todayLog {
                        NotificationManager.shared.scheduleDailySummary(sleepMinutes: log.sleepMinutes, recoveryScore: model.recoveryScore(for: log))
                    }
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        model.ring.onForeground()
                    }
                }
        }
    }
}

enum AppTab: Hashable {
    case today
    case trends
    case recovery
    case coach
    case settings
}

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @StateObject private var versionChecker = VersionChecker()
    @State private var tab: AppTab = .today

    var body: some View {
        ZStack {
            ScreenBackground()
            if model.settings.onboarded && model.settings.hasSignedIn {
                TabView(selection: $tab) {
                    TodayView(selectedTab: $tab)
                        .tabItem { Label("Today", systemImage: "circle.circle") }
                        .tag(AppTab.today)
                    TrendsView()
                        .tabItem { Label("Trends", systemImage: "chart.xyaxis.line") }
                        .tag(AppTab.trends)
                    RecoveryView()
                        .tabItem { Label("Recovery", systemImage: "heart.circle") }
                        .tag(AppTab.recovery)
                    AIChatView()
                        .environmentObject(model)
                        .tabItem { Label("Coach", systemImage: "bubble.left.and.bubble.right") }
                        .tag(AppTab.coach)
                    SettingsView()
                        .tabItem { Label("Settings", systemImage: "gearshape") }
                        .tag(AppTab.settings)
                }
                .tint(Palette.goldStrong)
                .toolbarBackground(Palette.surface.opacity(0.96), for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
            } else {
                OnboardingView()
            }
        }
        .task { versionChecker.check() }
        .alert("Update available", isPresented: $versionChecker.isUpdateAvailable) {
            Button("Download") {
                if let url = versionChecker.downloadURL {
                    UIApplication.shared.open(url)
                }
                versionChecker.dismiss()
            }
            Button("Later", role: .cancel) {
                versionChecker.dismiss()
            }
        } message: {
            Text("Version \(versionChecker.latestVersion ?? "") is available.\n\(versionChecker.releaseNotes ?? "")")
        }
    }
}
