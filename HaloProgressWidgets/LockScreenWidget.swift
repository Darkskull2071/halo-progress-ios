import WidgetKit
import SwiftUI

struct LockScreenProvider: TimelineProvider {
    func placeholder(in context: Context) -> LockEntry {
        LockEntry(date: Date(), overall: 70)
    }
    func getSnapshot(in context: Context, completion: @escaping (LockEntry) -> Void) {
        completion(LockEntry(date: Date(), overall: WidgetData.load()?.overall ?? 0))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<LockEntry>) -> Void) {
        let entry = LockEntry(date: Date(), overall: WidgetData.load()?.overall ?? 0)
        let timeline = Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(15 * 60)))
        completion(timeline)
    }
}

struct LockEntry: TimelineEntry {
    let date: Date
    let overall: Int
}

struct HaloProgressLockScreenWidget: Widget {
    let kind: String = "HaloProgressLockScreenWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: LockScreenProvider()) { entry in
            LockScreenView(entry: entry)
        }
        .configurationDisplayName("Halo Progress")
        .description("Overall progress on your lock screen.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular])
    }
}

struct LockScreenView: View {
    var entry: LockEntry
    @Environment(\.widgetFamily) var family
    var body: some View {
        if family == .accessoryCircular {
            ZStack {
                Gauge(value: Double(entry.overall) / 100.0) {
                    Text("")
                }
                .gaugeStyle(.accessoryCircular)
                Text("\(entry.overall)")
                    .font(.system(size: 14, weight: .bold))
            }
        } else {
            VStack(alignment: .leading) {
                Text("Halo Progress")
                    .font(.system(size: 12, weight: .bold))
                Text("Overall: \(entry.overall)/100")
                    .font(.system(size: 11))
            }
        }
    }
}
