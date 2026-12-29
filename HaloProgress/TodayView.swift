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
                waterCard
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

    private var topBar: some View {
        HStack {
            HStack(spacing: 8) {
                Image(systemName: "circle.circle.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(Palette.forest)
                Text("HALO PROGRESS")
                    .font(.system(size: 10.5, weight: .heavy))
                    .tracking(2)
                    .foregroundStyle(Palette.ink)
            }
            Spacer()
            Button {
                selectedTab = .settings
            } label: {
                Text(avatarLetter)
                    .font(.system(size: 17, weight: .semibold, design: .serif))
                    .foregroundStyle(Palette.forest)
                    .frame(width: 42, height: 42)
                    .background(Palette.surface)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Palette.line, lineWidth: 1))
                    .shadow(color: Color.black.opacity(0.05), radius: 6, x: 0, y: 3)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open settings")
        }
        .padding(.top, 4)
        .padding(.bottom, 4)
    }

    private var avatarLetter: String {
        let trimmed = model.settings.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.first.map { String($0).uppercased() } ?? "H"
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(DayKey.longLabel(for: today).uppercased())
                .font(.system(size: 10.5, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(Palette.muted)
            greetingText
        }
    }

    private var greetingText: Text {
        let greeting = DayKey.greeting()
        let name = model.settings.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = Text("\(greeting),")
            .font(.system(size: 38, weight: .regular, design: .serif))
            .foregroundColor(Palette.ink)
        if name.isEmpty {
            return base
        }
        return base + Text("\n") +
            Text("\(name).")
            .font(.system(size: 38, weight: .regular, design: .serif))
            .italic()
            .foregroundColor(Palette.goldStrong)
    }

    private var ringsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text("Daily rings")
                    .font(.system(size: 21, weight: .regular, design: .serif))
                    .foregroundStyle(Palette.cream)
                Spacer()
                statusChip
            }
            DailyRingsView(progress: progress)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            Rectangle()
                .fill(Palette.cream.opacity(0.13))
                .frame(height: 1)
            HStack(alignment: .top, spacing: 0) {
                ringLegend(
                    title: "Sleep",
                    color: Palette.ringSleep,
                    value: formatSleep(log?.sleepMinutes),
                    goal: "of \(formatSleepGoal(model.settings.sleepGoalHours))"
                )
                legendDivider
                ringLegend(
                    title: "Steps",
                    color: Palette.ringSteps,
                    value: formatSteps(log?.steps),
                    goal: "of \(formatSteps(model.settings.stepGoal))"
                )
                legendDivider
                ringLegend(
                    title: "Recovery",
                    color: Palette.ringRecovery,
                    value: model.recoveryScore(for: log).map(String.init) ?? "—",
                    goal: "of 100"
                )
            }
            .padding(.top, 14)
        }
        .ringsCardBackground()
    }

    private var statusChip: some View {
        HStack(spacing: 4) {
            if model.ring.state.isConnected && model.ring.syncStage != nil {
                ProgressView()
                    .controlSize(.mini)
                    .tint(Palette.cream)
                Text("Syncing")
            } else if log?.hasData == true {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                Text("Synced")
            } else {
                Text("No data yet")
            }
        }
        .font(.system(size: 10.5, weight: .bold))
        .foregroundStyle(log?.hasData == true || model.ring.syncStage != nil ? Color(hex: 0xF8E6BF) : Palette.cream.opacity(0.7))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Palette.cream.opacity(0.08))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Palette.cream.opacity(0.14), lineWidth: 1))
    }

    private var legendDivider: some View {
        Rectangle()
            .fill(Palette.cream.opacity(0.1))
            .frame(width: 1, height: 42)
            .padding(.horizontal, 10)
    }

    private func ringLegend(title: String, color: Color, value: String, goal: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                RingDot(color: color)
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Palette.cream.opacity(0.72))
            }
            Text(value)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Palette.cream)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(goal)
                .font(.system(size: 10.5))
                .foregroundStyle(Palette.cream.opacity(0.68))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var actions: some View {
        VStack(spacing: 9) {
            if model.ring.state == .connected {
                Button {
                    model.syncNow()
                } label: {
                    HStack(spacing: 8) {
                        if model.ring.syncStage != nil {
                            ProgressView()
                                .controlSize(.small)
                                .tint(Color(hex: 0x1C2A22))
                            Text(model.ring.syncStage ?? "Syncing…")
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                            Text("Sync now")
                        }
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(model.ring.syncStage != nil)
            } else if model.ring.state == .connecting || model.ring.state == .reconnecting {
                Button {
                    showPairing = true
                } label: {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small).tint(Color(hex: 0x1C2A22))
                        Text(model.ring.state == .reconnecting ? "Reconnecting to your ring…" : "Connecting to your ring…")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
            } else {
                Button {
                    showPairing = true
                } label: {
                    Label("Connect your ring", systemImage: "dot.radiowaves.left.and.right")
                }
                .buttonStyle(PrimaryButtonStyle())
            }

            if !model.isDemo {
                Button {
                    editorTarget = EditorTarget(day: today)
                } label: {
                    Label(log?.hasData == true ? "Edit today's log" : "Add today's log by hand", systemImage: "square.and.pencil")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
        .padding(.top, 2)
    }

    private var weekCard: some View {
        let days = DayKey.lastNDays(7, endingAt: today)
        let loggedCount = days.filter { model.logs[$0]?.hasData == true }.count
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                SectionTitle(eyebrow: "This week", title: "Your check-ins")
                Spacer()
                if model.streak > 0 {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(Color(hex: 0xA45232))
                        Text("\(model.streak)-day streak")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Palette.goldInk)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Palette.goldSoft)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color(hex: 0xE8D3A8), lineWidth: 1))
                }
            }
            HStack(spacing: 4) {
                ForEach(days, id: \.self) { day in
                    let logged = model.logs[day]?.hasData == true
                    let isToday = day == today
                    Button {
                        editorTarget = EditorTarget(day: day)
                    } label: {
                        VStack(spacing: 7) {
                            Text(DayKey.weekday(for: day))
                                .font(.system(size: 10, weight: .bold))
                                .tracking(0.5)
                                .foregroundStyle(Palette.muted)
                            ZStack {
                                Circle()
                                    .fill(logged ? Palette.forest : Palette.surface2)
                                    .frame(width: 32, height: 32)
                                if !logged {
                                    Circle()
                                        .stroke(isToday ? Palette.goldStrong : Palette.line, lineWidth: isToday ? 2 : 1)
                                        .frame(width: 32, height: 32)
                                }
                                if logged {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 12, weight: .heavy))
                                        .foregroundStyle(Palette.goldSoft)
                                } else {
                                    Text(DayKey.dayNumber(for: day))
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(Palette.muted)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                    .disabled(model.isDemo)
                    .accessibilityLabel("Sample data for \(DayKey.longLabel(for: day))")
                }
            }
            .padding(.top, 16)
            Text("\(loggedCount) of the last 7 days logged.")
                .font(.system(size: 12.5))
                .foregroundStyle(Palette.muted)
                .padding(.top, 12)
        }
        .card()
    }

    private var recoveryCard: some View {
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
            HStack(alignment: .top) {
                SectionTitle(eyebrow: "Recovery", title: "Recovery signs")
                Spacer()
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(hex: 0xF6E3E7))
                        .frame(width: 40, height: 40)
                    Image(systemName: "heart.text.square.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(Color(hex: 0x944657))
                }
            }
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
        .background(Color(hex: 0xF8F3EA))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color(hex: 0xEFE6DA), lineWidth: 1))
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

    private var vitalsCard: some View {
        let columns = [
            GridItem(.flexible(), spacing: 12),
            GridItem(.flexible(), spacing: 12),
        ]
        return VStack(alignment: .leading, spacing: 15) {
            SectionTitle(eyebrow: "From your ring", title: "Vitals")
            LazyVGrid(columns: columns, spacing: 12) {
                vitalTile(
                    title: "Blood oxygen",
                    dot: Palette.active,
                    value: log?.spo2.map { "\(formatDecimal($0))%" },
                    unit: nil
                )
                vitalTile(
                    title: "Skin temp",
                    dot: Palette.steps,
                    value: log?.skinTempC.map { model.settings.temperatureDisplay($0) },
                    unit: nil
                )
                vitalTile(
                    title: "Stress",
                    dot: Palette.rhr,
                    value: log?.stress.map(String.init),
                    unit: "/ 100"
                )
                vitalTile(
                    title: "Deep sleep",
                    dot: Palette.sleep,
                    value: log?.deepSleepMinutes.map { formatSleep($0) },
                    unit: nil
                )
                vitalTile(
                    title: "Heart rate",
                    dot: Palette.rhr,
                    value: log?.restingHeartRate.map { "\($0)" },
                    unit: "bpm"
                )
                vitalTile(
                    title: "Weight",
                    dot: Palette.steps,
                    value: log?.weightKg.map { "\($0)" } ?? "\(model.settings.weightKg)",
                    unit: "kg"
                )
            }
        }
        .card()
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
        .background(Color(hex: 0xF8F3EA))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color(hex: 0xEFE6DA), lineWidth: 1))
    }

    private var waterCard: some View {
        let goal = model.settings.waterGoalGlasses
        let current = (model.todayLog?.waterGlasses) ?? 0
        let fraction = goal > 0 ? min(1.0, Double(current) / Double(goal)) : 0
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionTitle(eyebrow: "Hydration", title: "Water")
                Spacer()
                Text("\(current) of \(goal) glasses")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Palette.muted)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(hex: 0xEEE6DA))
                    Capsule().fill(Palette.hrv)
                        .frame(width: max(fraction > 0 ? 8 : 0, proxy.size.width * fraction))
                }
            }
            .frame(height: 8)
            HStack(spacing: 8) {
                Button {
                    var log = model.todayLog ?? DailyLog(day: today)
                    log.waterGlasses = (log.waterGlasses ?? 0) + 1
                    model.saveLog(log)
                    model.objectWillChange.send()
                } label: {
                    Label("Add glass", systemImage: "plus")
                }
                .buttonStyle(SecondaryButtonStyle(compact: true))
                Button {
                    var log = model.todayLog ?? DailyLog(day: today)
                    log.waterGlasses = max(0, (log.waterGlasses ?? 0) - 1)
                    model.saveLog(log)
                    model.objectWillChange.send()
                } label: {
                    Label("Remove", systemImage: "minus")
                }
                .buttonStyle(SecondaryButtonStyle(compact: true))
            }
        }
        .card()
    }

    private var insightText: String? {
        let weekDays = DayKey.lastNDays(7, endingAt: today)
        let week = weekDays.compactMap { model.logs[$0] }.filter { $0.hasData }
        guard !week.isEmpty else { return nil }
        let sleepGoal = Int(model.settings.sleepGoalHours * 60)
        let sleepHits = week.filter { ($0.sleepMinutes ?? 0) >= sleepGoal }.count
        let stepHits = week.filter { ($0.steps ?? 0) >= model.settings.stepGoal }.count
        if sleepHits >= 3 {
            return "You reached your sleep goal on \(sleepHits) of the last 7 days."
        }
        if stepHits >= 3 {
            return "You reached your step goal on \(stepHits) of the last 7 days."
        }
        if let todayLog = log, todayLog.hasData {
            let rings = progress
            if (rings.sleepPct ?? 0) >= 1, (rings.stepsPct ?? 0) >= 1, (rings.recoveryPct ?? 0) >= 1 {
                return "All three rings are closed today. A strong day — enjoy it."
            }
        }
        return "You have readings on \(week.count) of the last 7 days. That is how progress builds."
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
                colors: [Color(hex: 0xFBF2E2), Color(hex: 0xF7E8D3)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color(hex: 0xEAD5B4), lineWidth: 1))
    }
}
