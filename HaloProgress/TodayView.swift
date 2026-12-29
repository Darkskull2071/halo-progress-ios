import SwiftUI

struct TodayView: View {
    @EnvironmentObject private var model: AppModel
    @Binding var selectedTab: AppTab
    @State private var showPairing = false
    @State private var editorTarget: EditorTarget?

    private var today: String { DayKey.todayKey() }
    private var log: DailyLog? { model.todayLog }
    private var progress: RingProgress { model.progress(for: today) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                topBar
                header
                if model.isDemo {
                    InfoBanner(
                        title: "Sample data",
                        text: "These are example readings. Your own logs are kept.",
                        buttonTitle: "Hide"
                    ) {
                        model.clearDemo()
                    }
                }
                ringsCard
                actions
                if let error = model.ring.lastError, !model.ring.state.isConnected {
                    ErrorBanner(text: error)
                }
                weekCard
                recoveryCard
                vitalsCard
                if let insight = insightText {
                    insightCard(insight)
                }
                Text("Progress, not perfection.")
                    .font(.system(size: 14, weight: .regular, design: .serif))
                    .italic()
                    .foregroundStyle(Palette.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    .padding(.bottom, 12)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
        }
        .scrollIndicators(.hidden)
        .refreshable {
            model.syncNow()
            try? await Task.sleep(nanoseconds: 500_000_000)
        }
        .sheet(isPresented: $showPairing) {
            PairingView()
                .environmentObject(model)
        }
        .sheet(item: $editorTarget) { target in
            LogEditorView(day: target.day, existing: model.log(for: target.day))
                .environmentObject(model)
        }
    }

    // MARK: - Header