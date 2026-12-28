import SwiftUI

@main
struct HaloProgressApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .preferredColorScheme(.light)
                .task {
                    model.ring.prepareOnLaunch()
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
    case history
    case settings
}

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @State private var tab: AppTab = .today

    var body: some View {
        ZStack {
            ScreenBackground()
            if model.settings.onboarded {
                TabView(selection: $tab) {
                    TodayView(selectedTab: $tab)
                        .tabItem { Label("Today", systemImage: "circle.circle") }
                        .tag(AppTab.today)
                    TrendsView()
                        .tabItem { Label("Trends", systemImage: "chart.xyaxis.line") }
                        .tag(AppTab.trends)
                    HistoryView()
                        .tabItem { Label("History", systemImage: "list.bullet") }
                        .tag(AppTab.history)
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
    }
}
