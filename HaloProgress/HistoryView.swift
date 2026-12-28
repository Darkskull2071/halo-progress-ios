import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var model: AppModel
    @State private var editorTarget: EditorTarget?

    private var today: String { DayKey.todayKey() }

    private var loggedDays: [String] {
        model.logs.filter { $0.value.hasData }.keys.sorted(by: >)
    }

    private var groupedDays: [MonthGroup] {
        var order: [String] = []
        var map: [String: [String]] = [:]
        for day in loggedDays {
            let month = DayKey.monthLabel(for: day)
            if map[month] == nil { order.append(month) }
            map[month, default: []].append(day)
        }
        return order.map { MonthGroup(id: $0, month: $0, days: map[$0] ?? []) }
    }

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
                summary
                if loggedDays.isEmpty {
                    emptyCard
                } else {
                    ForEach(groupedDays) { group in
                        VStack(alignment: .leading, spacing: 9) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(group.month)
                                    .font(.system(size: 19, weight: .regular, design: .serif))
                                    .foregroundStyle(Palette.ink)
                                Spacer()
                                Text("\(group.days.count) \(group.days.count == 1 ? "day" : "days")")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(Palette.muted)
                            }
                            .padding(.horizontal, 2)
                            ForEach(group.days, id: \.self) { day in
                                if let log = model.logs[day] {
                                    if model.isDemo {
                                        historyRow(day: day, log: log)
                                    } else {
                                        Button {
                                            editorTarget = EditorTarget(day: day)
                                        } label: {
                                            historyRow(day: day, log: log)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                        .padding(.top, 6)
                    }
                }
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
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 7) {
                Text("YOUR DAYS")
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(1.5)
                    .foregroundStyle(Palette.muted)
                Text("History")
                    .font(.system(size: 38, weight: .regular, design: .serif))
                    .foregroundStyle(Palette.ink)
                Text("Every day you synced or logged, in one place.")
                    .font(.system(size: 14))
                    .foregroundStyle(Palette.muted)
                    .padding(.top, 2)
            }
            Spacer()
            if !model.isDemo {
                Button {
                    openNewLog()
                } label: {
                    Label("Add", systemImage: "plus")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color(hex: 0x1C2A22))
                        .padding(.horizontal, 13)
                        .padding(.vertical, 10)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: 0xECD18F), Color(hex: 0xD9B265)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .stroke(Color(hex: 0xB07C2D).opacity(0.35), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .padding(.bottom, 4)
            }
        }
    }

    private func openNewLog() {
        let target: String
        if model.log(for: today)?.hasData == true {
            target = DayKey.adding(days: -1, to: today)
        } else {
            target = today
        }
        editorTarget = EditorTarget(day: target)
    }

    private var summary: some View {
        HStack(spacing: 10) {
            statCard(eyebrow: "Days tracked", value: "\(loggedDays.count)", unit: loggedDays.count == 1 ? "day" : "days")
            statCard(eyebrow: "Current streak", value: "\(model.streak)", unit: model.streak == 1 ? "day" : "days")
        }
    }

    private func statCard(eyebrow: String, value: String, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(eyebrow.uppercased())
                .font(.system(size: 10, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(Palette.muted)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(value)
                    .font(.system(size: 31, weight: .regular, design: .serif))
                    .foregroundStyle(Palette.ink)
                Text(unit)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Palette.muted)
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(Palette.line, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.04), radius: 10, x: 0, y: 5)
    }

    private var emptyCard: some View {
        VStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(
                        RadialGradient(
                            colors: [Color(hex: 0x3C5C4B), Color(hex: 0x243B30), Color(hex: 0x192B22)],
                            center: .topTrailing,
                            startRadius: 10,
                            endRadius: 160
                        )
                    )
                    .frame(width: 120, height: 120)
                Image(systemName: "circle.circle.fill")
                    .font(.system(size: 46, weight: .regular))
                    .foregroundStyle(Palette.gold)
            }
            .padding(.top, 4)
            Text("No readings yet")
                .font(.system(size: 25, weight: .regular, design: .serif))
                .foregroundStyle(Palette.ink)
            Text("Connect your ring to sync your first day, or add a day by hand.")
                .font(.system(size: 13.5))
                .foregroundStyle(Palette.muted)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
            Button {
                openNewLog()
            } label: {
                Label("Add a day", systemImage: "plus")
            }
            .buttonStyle(PrimaryButtonStyle(compact: true))
            .padding(.top, 4)
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(Palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28).stroke(Palette.line, lineWidth: 1))
    }

    private func historyRow(day: String, log: DailyLog) -> some View {
        let recovery = model.recoveryScore(for: log)
        return HStack(alignment: .top, spacing: 11) {
            VStack(spacing: 1) {
                Text(DayKey.shortMonth(for: day))
                    .font(.system(size: 9.5, weight: .heavy))
                    .tracking(0.8)
                    .foregroundStyle(Palette.muted)
                Text(DayKey.dayNumber(for: day))
                    .font(.system(size: 24, weight: .regular, design: .serif))
                    .foregroundStyle(Palette.ink)
            }
            .frame(width: 46)
            .padding(.vertical, 7)
            .background(Palette.surface2)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(hex: 0xECE2D4), lineWidth: 1))

            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .top, spacing: 6) {
                    miniMetric(title: "Sleep", value: formatSleep(log.sleepMinutes), dot: Palette.sleep)
                    miniMetric(title: "Steps", value: formatSteps(log.steps), dot: Palette.steps)
                    miniMetric(
                        title: "Recovery",
                        value: recovery.map(String.init) ?? "—",
                        dot: Palette.active
                    )
                }
                if !log.note.isEmpty {
                    Text(log.note)
                        .font(.system(size: 13, weight: .regular, design: .serif))
                        .italic()
                        .foregroundStyle(Palette.ink2)
                        .lineLimit(2)
                        .padding(.leading, 8)
                        .overlay(alignment: .leading) {
                            Rectangle()
                                .fill(Color(hex: 0xDDBD85))
                                .frame(width: 2)
                        }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Palette.muted.opacity(0.55))
                .padding(.top, 14)
        }
        .padding(11)
        .background(Palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(Palette.line.opacity(0.9), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.04), radius: 9, x: 0, y: 4)
    }

    private func miniMetric(title: String, value: String, dot: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 3) {
                RingDot(color: dot)
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Text(value)
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
