import SwiftUI
import Charts

enum TrendMetric: String, CaseIterable, Identifiable {
    case sleep
    case steps
    case rhr
    case hrv
    case weight

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sleep: return "Sleep"
        case .steps: return "Steps"
        case .rhr: return "Resting HR"
        case .hrv: return "HRV"
        case .weight: return "Weight"
        }
    }

    var icon: String {
        switch self {
        case .sleep: return "moon.stars.fill"
        case .steps: return "figure.walk"
        case .rhr: return "heart.fill"
        case .hrv: return "waveform.path.ecg"
        case .weight: return "scalemass.fill"
        }
    }

    var color: Color {
        switch self {
        case .sleep: return Palette.sleep
        case .steps: return Palette.steps
        case .rhr: return Palette.rhr
        case .hrv: return Palette.hrv
        case .weight: return Palette.steps
        }
    }

    func value(from log: DailyLog) -> Double? {
        switch self {
        case .sleep: return log.sleepMinutes.map { Double($0) / 60.0 }
        case .steps: return log.steps.map { Double($0) }
        case .rhr: return log.restingHeartRate.map { Double($0) }
        case .hrv: return log.hrv.map { Double($0) }
        case .weight: return log.weightKg.map { Double($0) }
        }
    }

    func display(_ value: Double) -> String {
        switch self {
        case .sleep:
            return formatSleep(Int((value * 60).rounded()))
        case .steps:
            return formatSteps(Int(value.rounded()))
        case .rhr:
            return "\(Int(value.rounded())) bpm"
        case .hrv:
            return "\(Int(value.rounded())) ms"
        case .weight:
            return "\(Int(value.rounded())) kg"
        }
    }

    func axisLabel(_ value: Double) -> String {
        switch self {
        case .sleep:
            return String(format: "%.0fh", value)
        case .steps:
            return value >= 1000 ? String(format: "%.0fk", value / 1000) : "\(Int(value.rounded()))"
        default:
            return "\(Int(value.rounded()))"
        }
    }
}

struct TrendPoint: Identifiable {
    let id: String
    let date: Date
    let value: Double
}

struct TrendsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var period = 7
    @State private var metric: TrendMetric = .sleep

    private var today: String { DayKey.todayKey() }

    private var days: [String] {
        DayKey.lastNDays(period, endingAt: today)
    }

    private var points: [TrendPoint] {
        days.compactMap { day in
            guard let log = model.logs[day], let value = metric.value(from: log),
                  let date = DayKey.date(from: day) else { return nil }
            return TrendPoint(id: day, date: date, value: value)
        }
    }

    private var average: Double? {
        guard !points.isEmpty else { return nil }
        return points.map(\.value).reduce(0, +) / Double(points.count)
    }

    private var best: Double? {
        let values = points.map(\.value)
        if metric == .rhr {
            return values.min()
        }
        return values.max()
    }

    private var latest: Double? {
        points.last?.value
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                periodControls
                metricPicker
                chartCard
                goalRhythmCard
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("YOUR PATTERNS")
                .font(.system(size: 10.5, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(Palette.muted)
            Text("Trends")
                .font(.system(size: 38, weight: .regular, design: .serif))
                .foregroundStyle(Palette.ink)
            Text("See how sleep, steps, and recovery signs change over time.")
                .font(.system(size: 14))
                .foregroundStyle(Palette.muted)
                .padding(.top, 2)
        }
    }

    private var periodControls: some View {
        HStack {
            HStack(spacing: 2) {
                periodButton(title: "7 days", value: 7)
                periodButton(title: "30 days", value: 30)
            }
            .padding(3)
            .background(Color(hex: 0xEAE1D4))
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            Spacer()
            Text("\(points.count) \(points.count == 1 ? "day" : "days") with data")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(Palette.muted)
        }
    }

    private func periodButton(title: String, value: Int) -> some View {
        Button {
            period = value
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(period == value ? Palette.ink : Palette.muted)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(period == value ? Palette.surface : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .shadow(color: period == value ? Color.black.opacity(0.1) : .clear, radius: 3, x: 0, y: 2)
        }
        .buttonStyle(.plain)
    }

    private var metricPicker: some View {
        HStack(spacing: 4) {
            ForEach(TrendMetric.allCases) { item in
                Button {
                    metric = item
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.icon)
                            .font(.system(size: 15, weight: .semibold))
                        Text(item.title)
                            .font(.system(size: 10.5, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                    }
                    .foregroundStyle(metric == item ? Palette.ink : Palette.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(metric == item ? Palette.surface : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .shadow(color: metric == item ? Color.black.opacity(0.08) : .clear, radius: 4, x: 0, y: 2)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Palette.surface2)
        .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 17).stroke(Color(hex: 0xEEE5D8), lineWidth: 1))
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(metric.title) · latest")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(Palette.muted)
                    Text(latest.map(metric.display) ?? "—")
                        .font(.system(size: 34, weight: .regular, design: .serif))
                        .foregroundStyle(Palette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(period)-day average")
                        .font(.system(size: 11))
                        .foregroundStyle(Palette.muted)
                    Text(average.map(metric.display) ?? "—")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(Palette.ink2)
                }
                .padding(.bottom, 4)
            }

            if points.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "chart.xyaxis.line")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(Palette.muted.opacity(0.7))
                    Text("No \(metric.title.lowercased()) readings in this period.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Palette.muted)
                    Text("Connect your ring and sync, or add a log by hand.")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.muted.opacity(0.85))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 210)
                .background(Palette.surface2)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else {
                Chart(points) { point in
                    AreaMark(
                        x: .value("Day", point.date),
                        y: .value(metric.title, point.value)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [metric.color.opacity(0.32), metric.color.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .interpolationMethod(.catmullRom)

                    LineMark(
                        x: .value("Day", point.date),
                        y: .value(metric.title, point.value)
                    )
                    .foregroundStyle(metric.color)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.catmullRom)

                    PointMark(
                        x: .value("Day", point.date),
                        y: .value(metric.title, point.value)
                    )
                    .foregroundStyle(metric.color)
                    .symbolSize(points.count <= 7 ? 34 : 12)
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { value in
                        AxisGridLine().foregroundStyle(Palette.line.opacity(0.4))
                        AxisValueLabel {
                            if let date = value.as(Date.self) {
                                Text(date, format: .dateTime.month(.abbreviated).day())
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(Palette.muted)
                            }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                        AxisGridLine().foregroundStyle(Palette.line.opacity(0.6))
                        AxisValueLabel {
                            if let number = value.as(Double.self) {
                                Text(metric.axisLabel(number))
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(Palette.muted)
                            }
                        }
                    }
                }
                .frame(height: 210)
                .padding(.top, 4)
            }

            if !points.isEmpty {
                Rectangle().fill(Palette.line).frame(height: 1)
                HStack(spacing: 10) {
                    chartStat(title: "Average", value: average.map(metric.display) ?? "—")
                    chartStat(title: metric == .rhr ? "Lowest" : "Best", value: best.map(metric.display) ?? "—")
                    chartStat(title: "Days", value: "\(points.count)")
                }
            }

            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "info.circle")
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.muted)
                    .padding(.top, 1)
                Text("Ring readings are wellness estimates, not medical measurements.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Palette.muted)
            }
            .padding(.top, 2)
        }
        .card(padding: 16)
    }

    private func chartStat(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(Palette.muted)
            Text(value)
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var goalRhythmCard: some View {
        let periodLogs = days.compactMap { model.logs[$0] }
        let sleepGoal = Int(model.settings.sleepGoalHours * 60)
        let sleepHits = periodLogs.filter { ($0.sleepMinutes ?? 0) >= sleepGoal }.count
        let stepHits = periodLogs.filter { ($0.steps ?? 0) >= model.settings.stepGoal }.count
        return VStack(alignment: .leading, spacing: 14) {
            SectionTitle(eyebrow: "Goal rhythm", title: "Days you reached your goal")
            Text("Small, steady days add up. Here is how often you met each goal in the last \(period) days.")
                .font(.system(size: 12.5))
                .foregroundStyle(Palette.muted)
                .lineSpacing(2)
            goalBar(title: "Sleep goal", count: sleepHits, total: period, color: Palette.sleep)
            goalBar(title: "Step goal", count: stepHits, total: period, color: Palette.steps)
        }
        .card(padding: 18)
    }

    private func goalBar(title: String, count: Int, total: Int, color: Color) -> some View {
        let fraction = total > 0 ? min(1, Double(count) / Double(total)) : 0
        return VStack(alignment: .leading, spacing: 7) {
            HStack {
                HStack(spacing: 6) {
                    RingDot(color: color)
                    Text(title)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(Palette.ink)
                }
                Spacer()
                Text("\(count) of \(total) days")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Palette.muted)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(hex: 0xEEE6DA))
                    Capsule().fill(color)
                        .frame(width: max(fraction > 0 ? 8 : 0, proxy.size.width * fraction))
                }
            }
            .frame(height: 8)
        }
    }
}
