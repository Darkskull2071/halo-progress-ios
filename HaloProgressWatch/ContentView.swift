import SwiftUI

struct ContentView: View {
    @StateObject private var session = WatchSessionManager.shared
    @State private var activated = false

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                Text("Halo Progress")
                    .font(.headline)
                if let data = session.data {
                    VStack(spacing: 6) {
                        ringRow(title: "Sleep", pct: data.sleepPct, text: data.sleepText, color: .blue)
                        ringRow(title: "Steps", pct: data.stepsPct, text: data.stepsText, color: .green)
                        ringRow(title: "Recovery", pct: data.recoveryPct, text: data.recoveryText, color: .orange)
                    }
                    Text("Water: \(data.waterCurrent)/\(data.waterGoal)")
                        .font(.caption)
                    Text("Updated \(data.updatedAt, style: .relative)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Open the iPhone app to sync your ring.")
                        .font(.caption)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                }
            }
            .padding()
        }
        .onAppear {
            if !activated {
                WatchSessionManager.shared.activate()
                activated = true
            }
        }
    }

    private func ringRow(title: String, pct: Double?, text: String, color: Color) -> some View {
        HStack {
            Text(title).font(.caption).frame(width: 60, alignment: .leading)
            ProgressView(value: pct ?? 0)
                .tint(color)
            Text(text).font(.caption2).frame(width: 50, alignment: .trailing)
        }
    }
}
