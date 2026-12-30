import Foundation
import Combine
import HealthKit

@MainActor
final class AppModel: ObservableObject {
    @Published var settings: UserSettings {
        didSet {
            guard !isLoading else { return }
            persistSettings()
            applySettingsToRing()
            NotificationManager.shared.scheduleBedtime(hour: settings.bedtimeHour, minute: settings.bedtimeMinute, enabled: settings.bedtimeReminderEnabled)
            NotificationManager.shared.scheduleMoveReminder(hour: settings.moveHour, minute: settings.moveMinute, enabled: settings.moveReminderEnabled)
        }
    }
    @Published private var storedLogs: [String: DailyLog] = [:]
    @Published private var demoLogs: [String: DailyLog] = [:]
    @Published private(set) var isDemo = false

    /// Logs shown in the app. Sample data is an overlay and never replaces saved logs.
    var logs: [String: DailyLog] {
        isDemo ? demoLogs : storedLogs
    }

    let ring = RingBLEManager()
    let healthKit = HealthKitManager()

    private let defaults: UserDefaults
    private var isLoading = true
    private var ringSubscription: AnyCancellable?

    private enum Keys {
        static let settings = "haloProgress.settings.v1"
        static let logs = "haloProgress.logs.v1"
        static let demo = "haloProgress.isDemo.v1"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        var loadedSettings = UserSettings()
        if let data = defaults.data(forKey: Keys.settings),
           let decoded = try? JSONDecoder().decode(UserSettings.self, from: data) {
            loadedSettings = decoded.sanitized()
        }
        settings = loadedSettings

        if let data = defaults.data(forKey: Keys.logs),
           let decoded = try? JSONDecoder().decode([String: DailyLog].self, from: data) {
            storedLogs = decoded.mapValues { $0.sanitized() }
        }
        isDemo = defaults.bool(forKey: Keys.demo)
        if isDemo {
            demoLogs = DemoData.logs()
        }
        isLoading = false

        applySettingsToRing()
        Task { await syncHealthKit() }
        ring.onSyncFinished = { [weak self] aggregates in
            self?.applyRing(aggregates)
        }
        ringSubscription = ring.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }
    }

    // MARK: - Ring bridge

    private func applySettingsToRing() {
        ring.configuration = RingConfiguration(
            profile: RingProfile(
                age: settings.age,
                heightCm: settings.heightCm,
                weightKg: settings.weightKg,
                isMale: settings.sex == .male
            ),
            stepGoal: settings.stepGoal,
            hrEnabled: settings.hrMonitoringEnabled,
            hrIntervalMinutes: settings.hrIntervalMinutes,
            spo2Enabled: settings.spo2MonitoringEnabled
        )
    }

    func syncHealthKit() async {
        guard healthKit.isAvailable else { return }
        _ = await healthKit.requestAuthorization()
        async let stepsTask = healthKit.fetchTodaySteps()
        async let sleepTask = healthKit.fetchLastNightSleepMinutes()
        async let hrTask = healthKit.fetchRestingHeartRate()
        let (steps, sleep, hr) = await (stepsTask, sleepTask, hrTask)
        var log = storedLogs[DayKey.todayKey()] ?? DailyLog(day: DayKey.todayKey())
        if let v = steps { log.steps = v }
        if let v = sleep { log.sleepMinutes = v }
        if let v = hr { log.restingHeartRate = v }
        log.updatedAt = Date()
        if log.hasData { storedLogs[log.day] = log.sanitized() }
        persistLogs()
        objectWillChange.send()
        sendToWidget()
    }

    func saveWaterToHealthKit() async -> Bool {
        guard settings.healthWriteConsentGiven else { return false }
        _ = await healthKit.requestWriteAuthorization()
        let glasses = todayLog?.waterGlasses ?? 0
        return await healthKit.saveWater(glasses: glasses)
    }

    func saveWeightToHealthKit() async -> Bool {
        guard settings.healthWriteConsentGiven else { return false }
        _ = await healthKit.requestWriteAuthorization()
        return await healthKit.saveWeight(kg: settings.weightKg)
    }

    func saveWorkoutToHealthKit(activityType: HKWorkoutActivityType, durationMinutes: Int) async -> Bool {
        guard settings.healthWriteConsentGiven else { return false }
        _ = await healthKit.requestWriteAuthorization()
        return await healthKit.saveWorkout(activityType: activityType, durationMinutes: durationMinutes)
    }

    func syncNow() {
        ring.syncNow()
        Task { await syncHealthKit() }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            self.sendToWatch()
            self.sendToWidget()
        }
    }

    func sendToWatch() {
        let log = todayLog
        let progress = self.progress(for: DayKey.todayKey())
        let data = WatchData(
            sleepPct: progress.sleepPct,
            stepsPct: progress.stepsPct,
            recoveryPct: progress.recoveryPct,
            overall: progress.overall,
            sleepText: formatSleep(log?.sleepMinutes),
            stepsText: formatSteps(log?.steps),
            recoveryText: recoveryScore(for: log).map(String.init) ?? "—",
            waterCurrent: log?.waterGlasses ?? 0,
            waterGoal: settings.waterGoalGlasses,
            updatedAt: Date()
        )
        WatchSyncManager.shared.send(data)
    }

    func sendToWidget() {
        let log = todayLog
        let progress = self.progress(for: DayKey.todayKey())
        let data = WidgetData(
            sleepPct: progress.sleepPct,
            stepsPct: progress.stepsPct,
            recoveryPct: progress.recoveryPct,
            overall: progress.overall,
            sleepText: formatSleep(log?.sleepMinutes),
            stepsText: formatSteps(log?.steps),
            recoveryText: recoveryScore(for: log).map(String.init) ?? "—",
            updatedAt: Date()
        )
        data.save()
    }

    private func applyRing(_ aggregates: [RingAggregate]) {
        if isDemo {
            isDemo = false
            demoLogs = [:]
            persistDemo()
        }
        guard !aggregates.isEmpty else { return }
        for aggregate in aggregates {
            var log = storedLogs[aggregate.day] ?? DailyLog(day: aggregate.day)
            if let value = aggregate.sleepMinutes { log.sleepMinutes = value }
            if let value = aggregate.deepSleepMinutes { log.deepSleepMinutes = value }
            if let value = aggregate.steps { log.steps = value }
            if let value = aggregate.restingHeartRate { log.restingHeartRate = value }
            if let value = aggregate.hrv { log.hrv = value }
            if let value = aggregate.spo2 { log.spo2 = value }
            if let value = aggregate.skinTempC { log.skinTempC = value }
            if let value = aggregate.stress { log.stress = value }
            log.updatedAt = Date()
            storedLogs[aggregate.day] = log.sanitized()
        }
        persistLogs()
        objectWillChange.send()
        sendToWidget()
    }

    // MARK: - Logs

    func log(for day: String) -> DailyLog? {
        logs[day]
    }

    var todayLog: DailyLog? {
        logs[DayKey.todayKey()]
    }

    /// Saving is blocked while sample data is shown, so example values can never overwrite real logs.
    func saveLog(_ log: DailyLog) {
        guard !isDemo else { return }
        let clean = log.sanitized()
        if clean.hasData {
            storedLogs[clean.day] = clean
        } else {
            storedLogs.removeValue(forKey: clean.day)
        }
        persistLogs()
        sendToWatch()
        sendToWidget()
        if settings.healthWriteConsentGiven {
            Task { _ = await saveWaterToHealthKit() }
            if let weight = log.weightKg {
                if weight != settings.weightKg { settings.weightKg = weight }
                Task { _ = await saveWeightToHealthKit() }
            }
        }
    }

    func deleteLog(day: String) {
        guard !isDemo else { return }
        storedLogs.removeValue(forKey: day)
        persistLogs()
    }

    func clearAllLogs() {
        guard !isDemo else { return }
        storedLogs = [:]
        persistLogs()
    }

    // MARK: - Demo data

    func loadDemo() {
        if !settings.onboarded { settings.onboarded = true }
        demoLogs = DemoData.logs()
        isDemo = true
        persistDemo()
    }

    func clearDemo() {
        guard isDemo else { return }
        isDemo = false
        demoLogs = [:]
        persistDemo()
    }

    // MARK: - Progress helpers

    func progress(for day: String) -> RingProgress {
        ProgressMath.progress(for: logs[day], goals: settings)
    }

    var streak: Int {
        ProgressMath.streak(logs: logs)
    }

    func recoveryScore(for log: DailyLog?) -> Int? {
        ProgressMath.recoveryScore(for: log, sleepGoalHours: settings.sleepGoalHours)
    }

    // MARK: - Backup

    func exportBackupURL() -> URL? {
        let backup = BackupFile(settings: settings, logs: storedLogs)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(backup) else { return nil }
        let name = "HaloProgress-Backup-\(DayKey.todayKey()).json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    func exportCSVURL() -> URL? {
        var lines = ["day,sleepMinutes,deepSleepMinutes,steps,restingHeartRate,hrv,spo2,skinTempC,stress,waterGlasses,weightKg"]
        for day in DayKey.lastNDays(365, endingAt: DayKey.todayKey()) {
            guard let log = storedLogs[day] else { continue }
            let row: [String] = [
                day,
                log.sleepMinutes.map(String.init) ?? "",
                log.deepSleepMinutes.map(String.init) ?? "",
                log.steps.map(String.init) ?? "",
                log.restingHeartRate.map(String.init) ?? "",
                log.hrv.map(String.init) ?? "",
                log.spo2.map { String(format: "%.1f", $0) } ?? "",
                log.skinTempC.map { String(format: "%.1f", $0) } ?? "",
                log.stress.map(String.init) ?? "",
                log.waterGlasses.map(String.init) ?? "",
                log.weightKg.map(String.init) ?? ""
            ]
            lines.append(row.joined(separator: ","))
        }
        let csv = lines.joined(separator: "\n")
        let name = "HaloProgress-\(DayKey.todayKey()).csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try csv.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    // MARK: - Persistence

    private func persistSettings() {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: Keys.settings)
        }
    }

    private func persistLogs() {
        if let data = try? JSONEncoder().encode(storedLogs) {
            defaults.set(data, forKey: Keys.logs)
        }
    }

    private func persistDemo() {
        defaults.set(isDemo, forKey: Keys.demo)
    }
}
