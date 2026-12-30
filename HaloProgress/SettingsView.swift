import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showPairing = false
    @State private var showTerms = false
    @State private var showPrivacy = false
    @State private var exportURL: URL?
    @State private var showShare = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                accountCard
                ringCard
                healthCard
                appearanceCard
                remindersCard
                dataCard
                supportCard
                aboutCard
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
        }
        .scrollIndicators(.hidden)
        .sheet(isPresented: $showPairing) { PairingView().environmentObject(model) }
        .sheet(isPresented: $showShare) {
            if let url = exportURL { ShareSheet(items: [url]) }
        }
        .alert("Terms and conditions", isPresented: $showTerms) {
            Button("OK") { }
        } message: {
            Text("By using Halo Progress you agree to the terms and conditions.")
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Settings")
                .font(.system(size: 34, weight: .regular, design: .serif))
                .foregroundStyle(Palette.ink)
            Text("Your account, ring, and preferences.")
                .font(.system(size: 13))
                .foregroundStyle(Palette.muted)
        }
    }

    // MARK: - Account

    private var accountCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(Palette.forest.opacity(0.12)).frame(width: 46, height: 46)
                    Text(model.settings.name.prefix(1).uppercased())
                        .font(.system(size: 20, weight: .semibold, design: .serif))
                        .foregroundStyle(Palette.forest)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.settings.name.isEmpty ? "Signed in" : model.settings.name)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Palette.ink)
                    Text(model.settings.email)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Palette.muted)
                }
                Spacer()
                Button("Log out") {
                    model.signOut()
                }
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(Palette.danger)
            }
        }
        .card()
    }

    // MARK: - Ring

    private var ringCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(eyebrow: "Your ring", title: "Halo ring")
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.ring.state.label)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Palette.ink)
                    if let name = model.ring.connectedName {
                        Text(name)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Palette.muted)
                    }
                }
                Spacer()
                if model.ring.state.isConnected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Palette.active)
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
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
            } else {
                Button {
                    showPairing = true
                } label: {
                    Label("Connect your ring", systemImage: "dot.radiowaves.left.and.right")
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
        .card()
    }

    // MARK: - Health

    private var healthCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(eyebrow: "Apple Health", title: "Health access")
            Toggle("Read from Apple Health", isOn: $model.settings.healthKitEnabled)
                .onChange(of: model.settings.healthKitEnabled) { _, v in
                    if v { model.requestHealthKit() } else { model.settings.healthKitEnabled = false }
                    model.saveSettings()
                }
            Toggle("Write water, weight, workouts", isOn: $model.settings.healthWriteConsentGiven)
                .onChange(of: model.settings.healthWriteConsentGiven) { _, v in
                    if v { model.requestHealthKitWrite() }
                    model.saveSettings()
                }
            if model.settings.healthWriteConsentGiven {
                HStack(spacing: 8) {
                    Button("Save today's water") { model.saveWaterToHealthKit() }
                        .buttonStyle(SecondaryButtonStyle(compact: true))
                    Button("Save weight") { model.saveWeightToHealthKit() }
                        .buttonStyle(SecondaryButtonStyle(compact: true))
                }
            }
            StepperRow(
                icon: "drop.fill",
                tint: Palette.hrv,
                iconBackground: Color(hex: 0xF5EAD3),
                title: "Water goal",
                subtitle: "Glasses per day",
                valueText: "\(model.settings.waterGoalGlasses)",
                canDecrease: model.settings.waterGoalGlasses > 1,
                canIncrease: model.settings.waterGoalGlasses < 20,
                onDecrease: { model.settings.waterGoalGlasses -= 1; model.saveSettings() },
                onIncrease: { model.settings.waterGoalGlasses += 1; model.saveSettings() }
            )
        }
        .card()
    }

    // MARK: - Appearance

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(eyebrow: "Appearance", title: "Theme")
            Picker("Theme", selection: $model.settings.darkMode) {
                Text("System").tag(0)
                Text("Light").tag(1)
                Text("Dark").tag(2)
            }
            .pickerStyle(.segmented)
            .onChange(of: model.settings.darkMode) { _, _ in model.saveSettings() }
            SectionTitle(eyebrow: "Units", title: "Temperature")
            Picker("Temperature", selection: $model.settings.temperatureUnit) {
                Text("Celsius").tag(0)
                Text("Fahrenheit").tag(1)
            }
            .pickerStyle(.segmented)
            .onChange(of: model.settings.temperatureUnit) { _, _ in model.saveSettings() }
        }
        .card()
    }

    // MARK: - Reminders

    private var remindersCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(eyebrow: "Reminders", title: "Notifications")
            Toggle("Bedtime reminder", isOn: $model.settings.bedtimeReminderEnabled)
                .onChange(of: model.settings.bedtimeReminderEnabled) { _, _ in model.saveSettings() }
            if model.settings.bedtimeReminderEnabled {
                Stepper("Bedtime hour: \(model.settings.bedtimeHour)", value: $model.settings.bedtimeHour, in: 18...23)
                    .onChange(of: model.settings.bedtimeHour) { _, _ in model.saveSettings() }
            }
            Toggle("Move reminder", isOn: $model.settings.moveReminderEnabled)
                .onChange(of: model.settings.moveReminderEnabled) { _, _ in model.saveSettings() }
            if model.settings.moveReminderEnabled {
                Stepper("Move hour: \(model.settings.moveHour)", value: $model.settings.moveHour, in: 6...20)
                    .onChange(of: model.settings.moveHour) { _, _ in model.saveSettings() }
            }
        }
        .card()
    }

    // MARK: - Data

    private var dataCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(eyebrow: "Data", title: "Export")
            HStack(spacing: 8) {
                Button("Export CSV") {
                    exportURL = model.exportCSVURL()
                    showShare = true
                }
                .buttonStyle(SecondaryButtonStyle(compact: true))
                Button("Export backup") {
                    exportURL = model.exportBackupURL()
                    showShare = true
                }
                .buttonStyle(SecondaryButtonStyle(compact: true))
            }
        }
        .card()
    }

    // MARK: - Support

    private var supportCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(eyebrow: "Support", title: "Help")
            linkRow(icon: "questionmark.circle.fill", title: "Support", tint: Palette.hrv, background: Color(hex: 0xF5EAD3))
            linkRow(icon: "doc.text.fill", title: "Terms and conditions", tint: Palette.muted, background: Palette.surface2)
        }
        .card()
    }

    // MARK: - About

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Halo Progress")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Palette.ink)
                Spacer()
                Text("Version 0.9.1")
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.muted)
            }
            Button("Log out") { model.signOut() }
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(Palette.danger)
        }
        .card()
    }

    private func linkRow(icon: String, title: String, tint: Color, background: Color) -> some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(background)
                    .frame(width: 34, height: 34)
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tint)
            }
            Text(title)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(Palette.ink)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Palette.muted)
        }
    }
}
