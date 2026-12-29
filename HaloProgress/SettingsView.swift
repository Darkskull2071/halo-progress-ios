import SwiftUI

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
                loggingCard
                dataCard
                linksCard
                aboutCard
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
                        Label("Find ring", systemImage: "bell.fill")
                    }
                    .buttonStyle(SecondaryButtonStyle(compact: true))
                }
            }

            HStack(spacing: 8) {
                Button {
                    showPairing = true
                } label: {
                    Label(model.ring.state.isConnected ? "Re-pair ring" : "Pair a ring", systemImage: "antenna.radiowaves.left.and.right")
                }
                .buttonStyle(SecondaryButtonStyle(compact: true))

                if model.ring.state.isConnected {
                    Button {
                        showForgetConfirm = true
                    } label: {
                        Label("Forget ring", systemImage: "xmark.circle")
                    }
                    .buttonStyle(SecondaryButtonStyle(compact: true))
                }
            }
        }
        .card(padding: 18)
    }

    private var goalsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(eyebrow: "Goals", title: "Daily targets")
            StepperRow(
                icon: "moon.fill",
                tint: Palette.sleep,
                iconBackground: Color(hex: 0xEAF0FA),
                title: "Sleep goal",
                subtitle: "Hours",
                valueText: "\(formatDecimal(model.settings.sleepGoalHours)) h",
                canDecrease: model.settings.sleepGoalHours > 5,
                canIncrease: model.settings.sleepGoalHours < 12,
                onDecrease: { model.settings.sleepGoalHours = max(5, model.settings.sleepGoalHours - 0.5) },
                onIncrease: { model.settings.sleepGoalHours = min(12, model.settings.sleepGoalHours + 0.5) }
            )
            Divider().overlay(Palette.line)
            StepperRow(
                icon: "figure.walk",
                tint: Palette.steps,
                iconBackground: Color(hex: 0xFDF3DD),
                title: "Step goal",
                subtitle: "Steps",
                valueText: "\(model.settings.stepGoal)",
                canDecrease: model.settings.stepGoal > 1000,
                canIncrease: model.settings.stepGoal < 100000,
                onDecrease: { model.settings.stepGoal = max(1000, model.settings.stepGoal - 100) },
                onIncrease: { model.settings.stepGoal = min(100000, model.settings.stepGoal + 100) }
            )
        }
        .card(padding: 18)
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 10.5, weight: .bold))
            .tracking(1.2)
            .foregroundStyle(Palette.muted)
    }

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

    private var loggingCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(eyebrow: "Logging", title: "Manual entries")
            Toggle(isOn: $model.settings.hrMonitoringEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Heart rate monitoring")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                    Text("Ask the ring to take heart rate readings.")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.muted)
                }
            }
            .tint(Palette.goldStrong)
            Divider().overlay(Palette.line)
            Toggle(isOn: $model.settings.spo2MonitoringEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Blood oxygen monitoring")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                    Text("Ask the ring for SpO2 readings.")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.muted)
                }
            }
            .tint(Palette.goldStrong)
            Divider().overlay(Palette.line)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Heart rate interval")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                    Spacer()
                    Text("\(model.settings.hrIntervalMinutes) min")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Palette.muted)
                }
                Slider(value: Binding(
                    get: { Double(model.settings.hrIntervalMinutes) },
                    set: { model.settings.hrIntervalMinutes = Int($0) }
                ), in: 5...120, step: 5)
                .tint(Palette.goldStrong)
            }
        }
        .card(padding: 18)
    }

    private var dataCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(eyebrow: "Data", title: "Your logs")
            Button {
                if let url = model.exportBackupURL() {
                    backupURL = url
                    showShare = true
                }
            } label: {
                Label("Export backup (JSON)", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(SecondaryButtonStyle())
            Button {
                showClearConfirm = true
            } label: {
                Label("Clear all logs", systemImage: "trash")
            }
            .buttonStyle(DangerButtonStyle())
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
                linkRow(icon: "questionmark.circle.fill", title: "Support", tint: Palette.rhr, background: Color(hex: 0xF6E3E7))
            }
        }
        .card(padding: 18)
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Button("Log out") {
                    var clean = model.settings.sanitized()
                    clean.onboarded = false
                    clean.hasSignedIn = false
                    clean.name = ""
                    model.settings = clean
                }
                .buttonStyle(.borderedProminent)
                .tint(Palette.danger)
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
}
