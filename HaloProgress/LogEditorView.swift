import SwiftUI

func formatDecimal(_ value: Double) -> String {
    let rounded = (value * 10).rounded() / 10
    if rounded == rounded.rounded() {
        return String(Int(rounded.rounded()))
    }
    return String(format: "%.1f", rounded)
}

private struct InputError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

struct LogEditorView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    let day: String
    let existing: DailyLog?

    @State private var chosenDate: Date
    @State private var sleepHours = ""
    @State private var sleepMinutesPart = ""
    @State private var steps = ""
    @State private var restingHR = ""
    @State private var hrv = ""
    @State private var spo2 = ""
    @State private var skinTemp = ""
    @State private var stress = ""
    @State private var note = ""
    @State private var showDeleteConfirm = false
    @State private var errorMessage: String?

    init(day: String, existing: DailyLog?) {
        self.day = day
        self.existing = existing
        _chosenDate = State(initialValue: DayKey.date(from: day) ?? Date())
        _sleepHours = State(initialValue: existing?.sleepMinutes.map { String($0 / 60) } ?? "")
        _sleepMinutesPart = State(initialValue: existing?.sleepMinutes.map { String($0 % 60) } ?? "")
        _steps = State(initialValue: existing?.steps.map(String.init) ?? "")
        _restingHR = State(initialValue: existing?.restingHeartRate.map(String.init) ?? "")
        _hrv = State(initialValue: existing?.hrv.map(String.init) ?? "")
        _spo2 = State(initialValue: existing?.spo2.map { formatDecimal($0) } ?? "")
        _skinTemp = State(initialValue: existing?.skinTempC.map { formatDecimal($0) } ?? "")
        _stress = State(initialValue: existing?.stress.map(String.init) ?? "")
        _note = State(initialValue: existing?.note ?? "")
    }

    private var targetDay: String {
        existing?.day ?? DayKey.key(from: chosenDate)
    }

    var body: some View {
        ZStack {
            ScreenBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(existing == nil ? "NEW LOG" : "EDIT LOG")
                                .font(.system(size: 10.5, weight: .bold))
                                .tracking(1.5)
                                .foregroundStyle(Palette.muted)
                            Text(DayKey.longLabel(for: targetDay))
                                .font(.system(size: 28, weight: .regular, design: .serif))
                                .foregroundStyle(Palette.ink)
                        }
                        Spacer()
                        Button("Cancel") { dismiss() }
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Palette.ink2)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Palette.surface)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Palette.line, lineWidth: 1))
                            .buttonStyle(.plain)
                            .padding(.top, 4)
                    }

                    if existing == nil {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("DAY")
                                .font(.system(size: 10.5, weight: .bold))
                                .tracking(1.3)
                                .foregroundStyle(Palette.muted)
                            DatePicker(
                                "Choose a day",
                                selection: $chosenDate,
                                in: ...Date(),
                                displayedComponents: .date
                            )
                            .labelsHidden()
                            .datePickerStyle(.compact)
                            .onChange(of: chosenDate) { _, newDate in
                                loadFields(from: model.log(for: DayKey.key(from: newDate)))
                            }
                        }
                        .card(padding: 15, radius: 20)
                    }

                    if let errorMessage {
                        ErrorBanner(text: errorMessage)
                    }

                    VStack(alignment: .leading, spacing: 14) {
                        Text("READINGS")
                            .font(.system(size: 10.5, weight: .bold))
                            .tracking(1.3)
                            .foregroundStyle(Palette.muted)
                        Grid(horizontalSpacing: 12, verticalSpacing: 14) {
                            GridRow {
                                inputField("Sleep hours", text: $sleepHours, keyboard: .numberPad)
                                inputField("Sleep minutes", text: $sleepMinutesPart, keyboard: .numberPad)
                            }
                            GridRow {
                                inputField("Steps", text: $steps, keyboard: .numberPad)
                                inputField("Resting HR", text: $restingHR, keyboard: .numberPad)
                            }
                            GridRow {
                                inputField("HRV (ms)", text: $hrv, keyboard: .numberPad)
                                inputField("SpO2 (%)", text: $spo2, keyboard: .decimalPad)
                            }
                            GridRow {
                                inputField("Skin temp (°C)", text: $skinTemp, keyboard: .decimalPad)
                                inputField("Stress (1–100)", text: $stress, keyboard: .numberPad)
                            }
                        }
                        Text("Leave a field blank to keep it empty. Sleep and temperature values from the ring are estimates.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Palette.muted)
                            .lineSpacing(2)
                    }
                    .card(padding: 16)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("NOTE")
                            .font(.system(size: 10.5, weight: .bold))
                            .tracking(1.3)
                            .foregroundStyle(Palette.muted)
                        TextField("How did today feel?", text: $note, axis: .vertical)
                            .font(.system(size: 15))
                            .foregroundStyle(Palette.ink)
                            .lineLimit(3...5)
                            .padding(12)
                            .background(Color(hex: 0xFFFDF9))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(Palette.lineStrong, lineWidth: 1)
                            )
                    }
                    .card(padding: 16)

                    Button(existing == nil ? "Save log" : "Save changes") {
                        save()
                    }
                    .buttonStyle(PrimaryButtonStyle())

                    if existing != nil {
                        Button("Delete this log") {
                            showDeleteConfirm = true
                        }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Palette.danger)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .buttonStyle(.plain)
                    }
                }
                .padding(20)
                .padding(.bottom, 20)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .confirmationDialog(
            "Delete the log for \(DayKey.longLabel(for: targetDay))?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete log", role: .destructive) {
                model.deleteLog(day: targetDay)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func inputField(_ title: String, text: Binding<String>, keyboard: UIKeyboardType) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .bold))
                .tracking(0.9)
                .foregroundStyle(Palette.muted)
            TextField("—", text: text)
                .keyboardType(keyboard)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Palette.ink)
                .padding(.horizontal, 11)
                .padding(.vertical, 11)
                .background(Color(hex: 0xFFFDF9))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Palette.lineStrong, lineWidth: 1)
                )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func loadFields(from log: DailyLog?) {
        sleepHours = log?.sleepMinutes.map { String($0 / 60) } ?? ""
        sleepMinutesPart = log?.sleepMinutes.map { String($0 % 60) } ?? ""
        steps = log?.steps.map(String.init) ?? ""
        restingHR = log?.restingHeartRate.map(String.init) ?? ""
        hrv = log?.hrv.map(String.init) ?? ""
        spo2 = log?.spo2.map { formatDecimal($0) } ?? ""
        skinTemp = log?.skinTempC.map { formatDecimal($0) } ?? ""
        stress = log?.stress.map(String.init) ?? ""
        note = log?.note ?? ""
        errorMessage = nil
    }

    private func parseOptionalInt(_ text: String, name: String) throws -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard let value = Int(trimmed) else {
            throw InputError(message: "\(name) must be a whole number.")
        }
        return value
    }

    private func parseOptionalDouble(_ text: String, name: String) throws -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard !trimmed.isEmpty else { return nil }
        guard let value = Double(trimmed) else {
            throw InputError(message: "\(name) must be a number.")
        }
        return value
    }

    private func save() {
        do {
            let hours = try parseOptionalInt(sleepHours, name: "Sleep hours")
            let minutes = try parseOptionalInt(sleepMinutesPart, name: "Sleep minutes")
            let parsedSteps = try parseOptionalInt(steps, name: "Steps")
            let parsedRHR = try parseOptionalInt(restingHR, name: "Resting heart rate")
            let parsedHRV = try parseOptionalInt(hrv, name: "HRV")
            let parsedSpO2 = try parseOptionalDouble(spo2, name: "SpO2")
            let parsedTemp = try parseOptionalDouble(skinTemp, name: "Skin temperature")
            let parsedStress = try parseOptionalInt(stress, name: "Stress")

            var log = model.log(for: targetDay) ?? DailyLog(day: targetDay)
            log.day = targetDay
            if hours != nil || minutes != nil {
                log.sleepMinutes = clampInt((hours ?? 0) * 60 + (minutes ?? 0), 0, 1440)
            } else {
                log.sleepMinutes = nil
            }
            if let parsedSteps, let parsedRHR, let parsedHRV, let parsedStress {
                log.steps = clampInt(parsedSteps, 0, 200000)
                log.restingHeartRate = clampInt(parsedRHR, 20, 250)
                log.hrv = clampInt(parsedHRV, 1, 400)
                log.stress = clampInt(parsedStress, 1, 100)
            } else {
                log.steps = parsedSteps.map { clampInt($0, 0, 200000) }
                log.restingHeartRate = parsedRHR.map { clampInt($0, 20, 250) }
                log.hrv = parsedHRV.map { clampInt($0, 1, 400) }
                log.stress = parsedStress.map { clampInt($0, 1, 100) }
            }
            log.spo2 = parsedSpO2.map { min(100, max(50, $0)) }
            log.skinTempC = parsedTemp.map { min(45, max(25, $0)) }
            log.note = String(note.prefix(280))
            log.updatedAt = Date()
            model.saveLog(log)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
