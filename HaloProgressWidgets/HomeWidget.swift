import WidgetKit
import SwiftUI

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> SimpleEntry {
        SimpleEntry(date: Date(), data: WidgetData(sleepPct: 0.8, stepsPct: 0.6, recoveryPct: 0.7, overall: 70, sleepText: "7h 20m", stepsText: "8,420", recoveryText: "72", updatedAt: Date()))
    }
    func getSnapshot(in context: Context, completion: @escaping (SimpleEntry) -> Void) {
        completion(SimpleEntry(date: Date(), data: WidgetData.load()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<SimpleEntry>) -> Void) {
        let entry = SimpleEntry(date: Date(), data: WidgetData.load())
        let timeline = Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(15 * 60)))
        completion(timeline)
    }
}

struct SimpleEntry: TimelineEntry {
    let date: Date
    let data: WidgetData?
}

struct HaloProgressWidget: Widget {
    let kind: String = "HaloProgressWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            HomeWidgetView(entry: entry)
        }
        .configurationDisplayName("Halo Progress")
        .description("Your daily rings at a glance.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct HomeWidgetView: View {
    var entry: SimpleEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Halo Progress")
                .font(.system(size: 12, weight: .bold))
            if let data = entry.data {
                HStack(spacing: 8) {
                    ring(label: "Sleep", pct: data.sleepPct ?? 0, color: .blue)
                    ring(label: "Steps", pct: data.stepsPct ?? 0, color: .green)
                    ring(label: "Recovery", pct: data.recoveryPct ?? 0, color: .orange)
                }
                Text("Updated \(data.updatedAt, style: .relative)")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            } else {
                Text("Open the app to sync.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .containerBackground(.fill.tertiary, for: .widget)
    }
    private func ring(label: String, pct: Double, color: Color) -> some View {
        VStack(spacing: 2) {
            ZStack {
                Circle().stroke(color.opacity(0.2), lineWidth: 4)
                Circle().trim(from: 0, to: pct).stroke(color, style: StrokeStyle(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90))
            }
            .frame(width: 36, height: 36)
            Text(label).font(.system(size: 9))
        }
    }
}
