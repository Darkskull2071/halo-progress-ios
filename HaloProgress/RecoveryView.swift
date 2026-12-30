import SwiftUI

struct RecoveryView: View {
    @EnvironmentObject private var model: AppModel
    @State private var editorTarget: EditorTarget?

    private var today: String { DayKey.todayKey() }
    private var log: DailyLog? { model.todayLog }
    private var progress: RingProgress { model.progress(for: today) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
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
                recoveryScoreCard
                signsCard
                sleepCard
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
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .sheet(item: $editorTarget) { target in
            LogEditorView(day: target.day, existing: model.log(for: target.day))
                .environmentObject(model)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("YOUR RECOVERY")
                .font(.system(size: 10.5, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(Palette.muted)
            Text("Recovery")
                .font(.system(size: 38, weight: .regular, design: .serif))
                .foregroundStyle(Palette.ink)
            Text("How ready your body is today.")
                .font(.system(size: 14))
                .foregroundStyle(Palette.muted)
                .padding(.top, 2)
        }
    }

    private var recoveryScoreCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(eyebrow: "Today", title: "Recovery score")
            HStack(alignment: .center, spacing: 18) {
                ZStack {
                    Circle()
                        .stroke(Palette.surface2, lineWidth: 14)
                        .frame(width: 110, height: 110)
                    if let pct = progress.recoveryPct {
                        Circle()
                            .trim(from: 0, to: max(0.001, min(1, pct)))
                            .stroke(Palette.active, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .frame(width: 110, height: 110)
                            .animation(.easeOut(duration: 0.8), value: pct)
                    }
                    VStack(spacing: 0) {
                        Text(model.recoveryScore(for: log).map(String.init) ?? "—")
                            .font(.system(size: 40, weight: .regular, design: .serif))
                            .foregroundStyle(Palette.ink)
                        Text("of 100")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Palette.muted)
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text(recoveryLabel)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Palette.ink)
                    Text(recoveryHint)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Palette.muted)
                        .lineSpacing(2.5)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .card()
    }

    private var recoveryLabel: String {
        guard let score = model.recoveryScore(for: log) else { return "No data yet" }
        if score >= 80 { return "Well recovered" }
        if score >= 60 { return "Ready to go" }
        if score >= 40 { return "Take it easy" }
        return "Rest day"
    }

    private var recoveryHint: String {
        guard model.recoveryScore(for: log) != nil else {
            return "Sync your ring or add a log to see your recovery."
        }
        return "Based on your heart rate variability, resting heart rate, and sleep."
    }

    private var signsCard: some View {
        let prior = priorValues()
        let rhrCompare = compare(
            value: log?.restingHeartRate,
            prior: prior.rhr,
            unit: "bpm",
            lowerIsBetter: true
        )
        let hrvCompare = compare(
            value: log?.hrv,
            prior: prior.hrv,
            unit: "ms",
            lowerIsBetter: false
        )
        return VStack(alignment: .leading, spacing: 16) {
            SectionTitle(eyebrow: "Recovery signs", title: "Vitals")
            HStack(spacing: 12) {
                recoveryTile(
                    title: "Resting heart rate",
                    dot: Palette.rhr,
                    value: log?.restingHeartRate.map(String.init),
                    unit: "bpm",
                    compare: rhrCompare
                )
                recoveryTile(
                    title: "HRV",
                    dot: Palette.hrv,
                    value: log?.hrv.map(String.init),
                    unit: "ms",
                    compare: hrvCompare
                )
            }
            HStack(spacing: 12) {
                vitalTile(title: "Deep sleep", dot: Palette.sleep, value: log?.deepSleepMinutes.map { formatSleep($0) }, unit: nil)
                vitalTile(title: "Stress", dot: Palette.rhr, value: log?.stress.map(String.init), unit: "/ 100")
            }
            HStack(spacing: 12) {
                vitalTile(title: "Blood oxygen", dot: Palette.active, value: log?.spo2.map { "\(formatDecimal($0))%" }, unit: nil)
                vitalTile(title: "Skin temp", dot: Palette.steps, value: log?.skinTempC.map { model.settings.temperatureDisplay($0) }, unit: nil)
            }
        }
        .card(padding: 18)
    }

    private func recoveryTile(
        title: String,
        dot: Color,
        value: String?,
        unit: String,
        compare: (text: String, color: Color)
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 5) {
                RingDot(color: dot)
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value ?? "—")
                    .font(.system(size: 30, weight: .regular, design: .serif))
                    .foregroundStyle(Palette.ink)
                if value != nil {
                    Text(unit)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Palette.muted)
                }
            }
            Text(compare.text)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(compare.color)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.surface2)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Palette.line, lineWidth: 1))
    }

    private func vitalTile(title: String, dot: Color, value: String?, unit: String?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                RingDot(color: dot)
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Palette.muted)
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value ?? "—")
                    .font(.system(size: 26, weight: .regular, design: .serif))
                    .foregroundStyle(Palette.ink)
                if let unit, value != nil {
                    Text(unit)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Palette.muted)
                }
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.surface2)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Palette.line, lineWidth: 1))
    }

    private var sleepCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(eyebrow: "Sleep", title: "Last night")
            HStack(spacing: 12) {
                vitalTile(title: "Sleep", dot: Palette.sleep, value: formatSleep(log?.sleepMinutes), unit: nil)
                vitalTile(title: "Deep sleep", dot: Palette.sleep, value: log?.deepSleepMinutes.map { formatSleep($0) }, unit: nil)
            }
            Button {
                editorTarget = EditorTarget(day: today)
            } label: {
                Label(log?.hasData == true ? "Edit today's log" : "Add today's log by hand", systemImage: "square.and.pencil")
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .card()
    }

    private func priorValues() -> (rhr: [Int], hrv: [Int]) {
        let days = DayKey.lastNDays(7, endingAt: DayKey.adding(days: -1, to: today))
        var rhr: [Int] = []
        var hrv: [Int] = []
        for day in days {
            guard let item = model.logs[day] else { continue }
            if let value = item.restingHeartRate { rhr.append(value) }
            if let value = item.hrv { hrv.append(value) }
        }
        return (rhr, hrv)
    }

    private func compare(
        value: Int?,
        prior: [Int],
        unit: String,
        lowerIsBetter: Bool
    ) -> (text: String, color: Color) {
        guard let value else {
            return ("No reading today", Palette.muted)
        }
        guard prior.count >= 2 else {
            return ("Keep syncing for a trend", Palette.muted)
        }
        let average = Double(prior.reduce(0, +)) / Double(prior.count)
        let diff = Int((Double(value) - average).rounded())
        if diff == 0 {
            return ("Same as your recent average", Palette.ink2)
        }
        let above = diff > 0
        let good = lowerIsBetter ? !above : above
        return (
            "\(abs(diff)) \(unit) \(above ? "above" : "below") your recent average",
            good ? Color(hex: 0x55794D) : Color(hex: 0xA45232)
        )
    }

    private var insightText: String? {
        guard let log = log, log.hasData else { return nil }
        let recovery = model.recoveryScore(for: log)
        if let score = recovery {
            if score >= 80 { return "You are well recovered. A good day for a harder workout." }
            if score >= 60 { return "You are ready to go. Listen to your body." }
            if score >= 40 { return "Take it easy today. Light movement is enough." }
            return "Consider a rest day. Recovery comes first."
        }
        return nil
    }

    private func insightCard(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color(hex: 0xB98634).opacity(0.16))
                    .frame(width: 36, height: 36)
                Image(systemName: "sparkles")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Palette.goldInk)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("A SMALL WIN")
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(1.4)
                    .foregroundStyle(Palette.goldInk)
                Text(text)
                    .font(.system(size: 18, weight: .regular, design: .serif))
                    .foregroundStyle(Color(hex: 0x3B3122))
                    .lineSpacing(2)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [Palette.goldSoft, Palette.goldSoft.opacity(0.6)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Palette.gold.opacity(0.4), lineWidth: 1))
    }
}
