import SwiftUI
import HealthKit

private struct DangerButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Palette.danger)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(Palette.danger.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showPairing = false
    @State private var showShare = false
    @State private var backupURL: URL?
    @State private var showClearConfirm = false
    @State private var showForgetConfirm = false
    @State private var showWorkoutSheet = false
    @State private var workoutMinutes = 30
    @State private var workoutTypeIndex = 0
    @State private var healthWriteStatus: String?

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                ringCard
                goalsCard
                preferencesCard
                remindersCard
                appearanceCard
                healthCard
                loggingCard
                dataCard
                linksCard
                aboutCard
                Button {
                    var clean = model.settings.sanitized()
                    clean.onboarded = false
                    clean.hasSignedIn = false
                    clean.name = ""
                    model.settings = clean
                } label: {
                    Label("Log out", systemImage: "rectangle.portrait.and.arrow.right")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(DangerButtonStyle())
                .padding(.top, 4)
                Text("Progress, not perfection.")
                    .font(.system(size: 13.5, weight: .regular, design: .serif))
                    .italic()
                    .foregroundStyle(Palette.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
                    .padding(.bottom, 12)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .sheet(isPresented: $showPairing) {
            PairingView()
                .environmentObject(model)
        }
        .sheet(isPresented: $showShare) {
            if let backupURL {
                ShareSheet(items: [backupURL])
            }
        }
        .confirmationDialog(
            "Clear all logs?",
            isPresented: $showClearConfirm,
            titleVisibility: .visible
        ) {
            Button("Clear all logs", role: .destructive) {
                model.clearAllLogs()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes every log from this iPhone. Your ring and settings stay.")
        }
        .confirmationDialog(
            "Forget this ring?",
            isPresented: $showForgetConfirm,
            titleVisibility: .visible
        ) {
            Button("Forget ring", role: .destructive) {
                model.ring.forget()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Halo Progress will disconnect and stop reconnecting. Your saved logs stay on this iPhone.")
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("YOUR APP")
                .font(.system(size: 10.5, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(Palette.muted)
            Text("Settings")
                .font(.system(size: 38, weight: .regular, design: .serif))
                .foregroundStyle(Palette.ink)
            Text("Tune your goals, ring, and data.")
                .font(.system(size: 14))
                .foregroundStyle(Palette.muted)
                .padding(.top, 2)
        }
    }

    // MARK: - Ring

    private var ringCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top) {
                SectionTitle(eyebrow: "Your ring", title: "Connection")
                Spacer()
                ringBadge
            }

            if model.ring.state.isConnected {
                HStack(spacing: 7) {
                    infoPill(
                        icon: "battery.75percent",
                        text: model.ring.batteryPercent.map { "\($0)%" } ?? "—"
                    )
                    infoPill(
                        icon: "internaldrive.fill",
                        text: "FW \(model.ring.firmwareVersion ?? "—")"
                    )
                    infoPill(
                        icon: "clock.arrow.circlepath",
                        text: lastSyncText
                    )
                }
                if let stage = model.ring.syncStage {
                    HStack(spacing: 7) {
                        ProgressView().controlSize(.small).tint(Palette.muted)
                        Text(stage)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(Palette.muted)
                    }
                }
            }

            if let error = model.ring.lastError, !model.ring.state.isConnected {
                ErrorBanner(text: error)
            }

            if model.ring.state.isConnected {
                HStack(spacing: 8) {
                    Button {
                        model.syncNow()
                    } label: {
                        if model.ring.syncStage != nil {
                            HStack(spacing: 6) {
                                ProgressView().controlSize(.mini).tint(Color(hex: 0x1C2A22))
                                Text("Syncing…")
                            }
                        } else {
                            Label("Sync now", systemImage: "arrow.triangle.2.circlepath")
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle(compact: true))
                    .disabled(model.ring.syncStage != nil)

                    Button {
                        model.ring.findRing()
                    } label: {
                        if model.ring.isFindingRing {
                            HStack(spacing: 6) {
                                ProgressView().controlSize(.mini)
                                Text("Ringing…")
                            }
                        } else {
                            Label("Find ring", systemImage: "bell.fill")
                        }
                    }
                    .buttonStyle(SecondaryButtonStyle(compact: true))
                    .disabled(model.ring.isFindingRing)
                }

                HStack(spacing: 8) {
                    Button {
                        model.ring.measureHeartRate()
                    } label: {
                        if model.ring.isMeasuringHeartRate {
                            HStack(spacing: 6) {
                                ProgressView().controlSize(.mini)
                                Text("Reading…")
                            }
                        } else {
                            Label("Check heart rate", systemImage: "heart.fill")
                        }
                    }
                    .buttonStyle(SecondaryButtonStyle(compact: true))
                    .disabled(model.ring.isMeasuringHeartRate)

                    if let heartRate = model.ring.liveHeartRate ?? model.ring.lastHeartRate {
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text("\(heartRate)")
                                .font(.system(size: 25, weight: .regular, design: .serif))
                                .foregroundStyle(Palette.ink)
                            Text("bpm")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Palette.muted)
                        }
                        .frame(minWidth: 72)
                    }
                }

                HStack(spacing: 8) {
                    Button("Disconnect") {
                        model.ring.disconnect()
                    }
                    .buttonStyle(SecondaryButtonStyle(compact: true))

                    Button("Forget ring") {
                        showForgetConfirm = true
                    }
                    .buttonStyle(SecondaryButtonStyle(compact: true))
                }
            } else {
                Button {
                    showPairing = true
                } label: {
                    Label("Connect your ring", systemImage: "dot.radiowaves.left.and.right")
                }
                .buttonStyle(PrimaryButtonStyle(compact: true))

                if model.ring.state == .connecting || model.ring.state == .reconnecting {
                    HStack(spacing: 7) {
                        ProgressView().controlSize(.small).tint(Palette.muted)
                        Text(model.ring.state == .reconnecting ? "Reconnecting to your ring…" : "Connecting to your ring…")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(Palette.muted)
                    }
                }

                if model.ring.hasSavedRing {
                    HStack(spacing: 8) {
                        Button("Reconnect saved ring") {
                            model.ring.reconnect()
                        }
                        .buttonStyle(SecondaryButtonStyle(compact: true))
                        .disabled(model.ring.state == .connecting || model.ring.state == .reconnecting)

                        Button("Forget") {
                            showForgetConfirm = true
                        }
                        .buttonStyle(SecondaryButtonStyle(compact: true))
                    }
                }
            }

            Text("Halo Progress connects to Halo rings that use the LuckRing app's Bluetooth service. It is not an official Halo app. Readings can be estimates.")
                .font(.system(size: 11.5))
                .foregroundStyle(Palette.muted)
                .lineSpacing(2.5)
        }
        .card(padding: 18)
    }

    private var ringBadge: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(badgeColor)
                .frame(width: 7, height: 7)
            Text(badgeText)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(badgeColor)
                .lineLimit(1)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(Palette.surface2)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Palette.line, lineWidth: 1))
    }

    private var badgeText: String {
        switch model.ring.state {
        case .connected: return "Connected"
        case .connecting: return "Connecting"
        case .reconnecting: return "Reconnecting"
        case .scanning: return "Scanning"
        case .failed, .idle: return "Not connected"
        }
    }

    private var badgeColor: Color {
        if model.ring.state.isConnected { return Color(hex: 0x55794D) }
        if case .failed(_) = model.ring.state { return Palette.danger }
        return Palette.muted
    }

    private var lastSyncText: String {
        guard let date = model.ring.lastSyncDate else { return "Not synced yet" }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return "Synced " + formatter.localizedString(for: date, relativeTo: Date())
    }

    private func infoPill(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 10.5, weight: .semibold))
            Text(text)
                .font(.system(size: 10.5, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(Palette.ink2)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .background(Palette.surface2)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    // MARK: - Goals

    private var goalsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(eyebrow: "Daily goals", title: "Your targets")
            StepperRow(
                icon: "moon.stars.fill",
                tint: Palette.sleep,
                iconBackground: Color(hex: 0xE5EEF6),
                title: "Sleep",
                subtitle: "Each night",
                valueText: formatSleepGoal(model.settings.sleepGoalHours),
                canDecrease: model.settings.sleepGoalHours > 5,
                canIncrease: model.settings.sleepGoalHours < 12,
                onDecrease: {
                    model.settings.sleepGoalHours = max(5, model.settings.sleepGoalHours - 0.5)
                },
                onIncrease: {
                    model.settings.sleepGoalHours = min(12, model.settings.sleepGoalHours + 0.5)
                }
            )
            .padding(.top, 15)
            Divider().overlay(Palette.line).padding(.vertical, 12)
            StepperRow(
                icon: "figure.walk",
                tint: Palette.steps,
                iconBackground: Color(hex: 0xF8E6DC),
                title: "Steps",
                subtitle: "Each day",
                valueText: formatSteps(model.settings.stepGoal),
                canDecrease: model.settings.stepGoal > 1000,
                canIncrease: model.settings.stepGoal < 100000,
                onDecrease: {
                    model.settings.stepGoal = max(1000, model.settings.stepGoal - 500)
                },
                onIncrease: {
                    model.settings.stepGoal = min(100000, model.settings.stepGoal + 500)
                }
            )
            Divider().overlay(Palette.line)
            StepperRow(
                icon: "drop.fill",
                tint: Palette.hrv,
                iconBackground: Color(hex: 0xEAF0FA),
                title: "Water goal",
                subtitle: "Glasses",
                valueText: "\(model.settings.waterGoalGlasses)",
                canDecrease: model.settings.waterGoalGlasses > 1,
                canIncrease: model.settings.waterGoalGlasses < 30,
                onDecrease: { model.settings.waterGoalGlasses = max(1, model.settings.waterGoalGlasses - 1) },
                onIncrease: { model.settings.waterGoalGlasses = min(30, model.settings.waterGoalGlasses + 1) }
            )
        }
        .card(padding: 18)
    }

    // MARK: - Profile

    private func fieldLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 10.5, weight: .bold))
            .tracking(1.2)
            .foregroundStyle(Palette.muted)
    }

    // MARK: - Preferences

    private var preferencesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(eyebrow: "App", title: "Preferences")
            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Temperature unit")
                Picker("Temperature unit", selection: $model.settings.temperatureUnit) {
                    Text("Celsius").tag("celsius")
                    Text("Fahrenheit").tag("fahrenheit")
                }
                .pickerStyle(.segmented)
            }
        }
        .card(padding: 18)
    }

    // MARK: - Health write-back

    private var healthCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(eyebrow: "Apple Health", title: "Save to Health")
            if !model.settings.healthWriteConsentGiven {
                Text("Allow Halo Progress to write water intake, weight, and workouts to Apple Health.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Palette.muted)
                    .lineSpacing(2.5)
                Button("I understand and agree") {
                    model.settings.healthWriteConsentGiven = true
                }
                .buttonStyle(PrimaryButtonStyle(compact: true))
            } else {
                if let status = healthWriteStatus {
                    Text(status)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(Palette.ink2)
                }
                HStack(spacing: 8) {
                    Button {
                        Task {
                            let ok = await model.saveWaterToHealthKit()
                            healthWriteStatus = ok ? "Water saved." : "Could not save water."
                        }
                    } label: {
                        Label("Save water", systemImage: "drop.fill")
                    }
                    .buttonStyle(SecondaryButtonStyle(compact: true))

                    Button {
                        Task {
                            let ok = await model.saveWeightToHealthKit()
                            healthWriteStatus = ok ? "Weight saved." : "Could not save weight."
                        }
                    } label: {
                        Label("Save weight", systemImage: "scalemass.fill")
                    }
                    .buttonStyle(SecondaryButtonStyle(compact: true))
                }
                Button {
                    showWorkoutSheet = true
                } label: {
                    Label("Log workout", systemImage: "figure.run")
                }
                .buttonStyle(SecondaryButtonStyle(compact: true))

                Button("Revoke Health write access") {
                    model.settings.healthWriteConsentGiven = false
                    healthWriteStatus = nil
                }
                .buttonStyle(DangerButtonStyle())
            }
        }
        .card(padding: 18)
        .sheet(isPresented: $showWorkoutSheet) {
            NavigationStack {
                VStack(spacing: 16) {
                    Picker("Type", selection: $workoutTypeIndex) {
                        Text("Walking").tag(0)
                        Text("Running").tag(1)
                        Text("Cycling").tag(2)
                        Text("Strength").tag(3)
                    }
                    .pickerStyle(.segmented)
                    Stepper("Duration: \(workoutMinutes) min", value: $workoutMinutes, in: 5...180, step: 5)
                    Button("Save workout") {
                        let types: [HKWorkoutActivityType] = [.walking, .running, .cycling, .traditionalStrengthTraining]
                        let type = types[workoutTypeIndex]
                        Task {
                            let ok = await model.saveWorkoutToHealthKit(activityType: type, durationMinutes: workoutMinutes)
                            healthWriteStatus = ok ? "Workout saved." : "Could not save workout."
                            showWorkoutSheet = false
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle(compact: true))
                }
                .padding()
                .navigationTitle("Log workout")
            }
        }
    }

    // MARK: - Logging

    private var remindersCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(eyebrow: "Reminders", title: "Notifications")
            Toggle(isOn: $model.settings.bedtimeReminderEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Bedtime reminder")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                    Text("Remind me to wind down.")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.muted)
                }
            }
            .tint(Palette.goldStrong)
            if model.settings.bedtimeReminderEnabled {
                HStack {
                    Text("Time")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                    Spacer()
                    DatePicker("", selection: Binding(
                        get: {
                            var c = DateComponents()
                            c.hour = model.settings.bedtimeHour
                            c.minute = model.settings.bedtimeMinute
                            return Calendar.current.date(from: c) ?? Date()
                        },
                        set: { date in
                            let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
                            model.settings.bedtimeHour = comps.hour ?? 22
                            model.settings.bedtimeMinute = comps.minute ?? 0
                        }
                    ), displayedComponents: .hourAndMinute)
                    .labelsHidden()
                }
            }
            Divider().overlay(Palette.line)
            Toggle(isOn: $model.settings.moveReminderEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Move reminder")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                    Text("Remind me to check my steps.")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.muted)
                }
            }
            .tint(Palette.goldStrong)
            if model.settings.moveReminderEnabled {
                HStack {
                    Text("Time")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                    Spacer()
                    DatePicker("", selection: Binding(
                        get: {
                            var c = DateComponents()
                            c.hour = model.settings.moveHour
                            c.minute = model.settings.moveMinute
                            return Calendar.current.date(from: c) ?? Date()
                        },
                        set: { date in
                            let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
                            model.settings.moveHour = comps.hour ?? 12
                            model.settings.moveMinute = comps.minute ?? 0
                        }
                    ), displayedComponents: .hourAndMinute)
                    .labelsHidden()
                }
            }
        }
        .card(padding: 18)
    }

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(eyebrow: "Appearance", title: "Theme")
            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Color scheme")
                Picker("Color scheme", selection: $model.settings.darkMode) {
                    Text("System").tag("system")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                }
                .pickerStyle(.segmented)
            }
        }
        .card(padding: 18)
    }

    private var loggingCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(eyebrow: "Between syncs", title: "Ring logging")
            Text("Ask your ring to record heart rate and blood oxygen on its own. You get these readings at your next sync. Turning them off can save ring battery.")
                .font(.system(size: 12.5))
                .foregroundStyle(Palette.muted)
                .lineSpacing(2.5)
                .padding(.top, 8)

            Toggle("Heart rate logging", isOn: $model.settings.hrMonitoringEnabled)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(Palette.ink)
                .tint(Palette.forest)
                .padding(.top, 12)

            if model.settings.hrMonitoringEnabled {
                StepperRow(
                    icon: "clock.fill",
                    tint: Palette.hrv,
                    iconBackground: Color(hex: 0xF5EAD3),
                    title: "Interval",
                    subtitle: "How often the ring checks",
                    valueText: "\(model.settings.hrIntervalMinutes) min",
                    canDecrease: model.settings.hrIntervalMinutes > 5,
                    canIncrease: model.settings.hrIntervalMinutes < 120,
                    onDecrease: {
                        model.settings.hrIntervalMinutes = max(5, model.settings.hrIntervalMinutes - 5)
                    },
                    onIncrease: {
                        model.settings.hrIntervalMinutes = min(120, model.settings.hrIntervalMinutes + 5)
                    }
                )
                .padding(.top, 12)
            }

            Divider().overlay(Palette.line).padding(.vertical, 12)

            Toggle("Blood oxygen logging", isOn: $model.settings.spo2MonitoringEnabled)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(Palette.ink)
                .tint(Palette.forest)
        }
        .card(padding: 18)
    }

    private var dataCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            SectionTitle(eyebrow: "Your data", title: "Backup")
            Text("Your logs stay in this app on this iPhone. Export a backup file to keep a separate copy of your real logs and settings.")
                .font(.system(size: 12.5))
                .foregroundStyle(Palette.muted)
                .lineSpacing(2.5)

            Button {
                if let url = model.exportBackupURL() {
                    backupURL = url
                    showShare = true
                }
            } label: {
                Label("Export backup", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(SecondaryButtonStyle(compact: true))

            Button {
                if let url = model.exportCSVURL() {
                    backupURL = url
                    showShare = true
                }
            } label: {
                Label("Export CSV", systemImage: "tablecells")
            }
            .buttonStyle(SecondaryButtonStyle(compact: true))

            if model.isDemo {
                Text("Sample data is showing now. Your own logs are hidden and safe.")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(Palette.ink2)
                    .lineSpacing(2.5)
                Button {
                    model.clearDemo()
                } label: {
                    Label("Hide sample data", systemImage: "sparkles")
                }
                .buttonStyle(SecondaryButtonStyle(compact: true))
            } else {
                Button {
                    model.loadDemo()
                } label: {
                    Label("Show sample data", systemImage: "sparkles")
                }
                .buttonStyle(SecondaryButtonStyle(compact: true))

                Button {
                    showClearConfirm = true
                } label: {
                    Label("Clear all logs", systemImage: "trash")
                }
                .buttonStyle(DangerButtonStyle())
            }
        }
        .card(padding: 18)
    }

    private var linksCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(eyebrow: "Help", title: "Privacy and support")
            Link(destination: URL(string: "https://darkskull2071.github.io/halo-progress-ios/privacy.html")!) {
                linkRow(icon: "hand.raised.fill", title: "Privacy policy", tint: Palette.active, background: Color(hex: 0xE5EFE0))
            }
            .padding(.top, 10)
            Divider().overlay(Palette.line).padding(.vertical, 4)
            Link(destination: URL(string: "https://darkskull2071.github.io/halo-progress-ios/support.html")!) {
                linkRow(icon: "questionmark.circle.fill", title: "Support", tint: Palette.hrv, background: Color(hex: 0xF5EAD3))
            }
        }
        .card(padding: 18)
    }

    private func linkRow(icon: String, title: String, tint: Color, background: Color) -> some View {
        HStack(spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(background)
                    .frame(width: 34, height: 34)
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint)
            }
            Text(title)
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(Palette.ink)
            Spacer()
            Image(systemName: "arrow.up.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Palette.muted.opacity(0.6))
        }
        .padding(.vertical, 7)
        .contentShape(Rectangle())
    }

    // MARK: - About

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Spacer()
                Text("v\(appVersion)")
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(Palette.muted)
            }
            Text("An independent personal tracker for Halo Ring 4. It is not connected to Halo or Coolwear and does not give medical advice.")
                .font(.system(size: 12))
                .foregroundStyle(Palette.muted)
                .lineSpacing(2.5)
            Text("Bluetooth support is based on public notes from the PulseLoop project. Readings from the ring can be estimates.")
                .font(.system(size: 12))
                .foregroundStyle(Palette.muted)
                .lineSpacing(2.5)
            Text("Your readings stay in this app on this iPhone. They are not sent to a server.")
                .font(.system(size: 12))
                .foregroundStyle(Palette.muted)
                .lineSpacing(2.5)
        }
        .card(padding: 18)
    }
}
