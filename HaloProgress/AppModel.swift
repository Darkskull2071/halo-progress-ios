import Foundation
import Combine

@MainActor
final class AppModel: ObservableObject {
    @Published var settings: UserSettings {
        didSet {
            guard !isLoading else { return }
            persistSettings()
            applySettingsToRing()
        }
    }
    @Published private(set) var logs: [String: DailyLog] = [:]
    @Published private(set) var isDemo = false

    let ring = RingBLEManager()

    private var isLoading = true
    private var ringSubscription: AnyCancellable?

    private enum Keys {
        static let settings = "haloProgress.settings.v1"
        static let logs = "haloProgress.logs.v1"
        static let demo = "haloProgress.isDemo.v1"
    }

    init() {
        var loadedSettings = UserSettings()
        if let data = UserDefaults.standard.data(forKey: Keys.settings),
           let decoded = try? JSONDecoder().decode(UserSettings.self, from: data) {
            loadedSettings = decoded.sanitized()
        }
        settings = loadedSettings

        if let data = UserDefaults.standard.data(forKey: Keys.logs),
           let decoded = try? JSONDecoder().decode([String: DailyLog].self, from: data) {
            logs = decoded.mapValues { $0.sanitized() }
        }
        isDemo = UserDefaults.standard.bool(forKey: Keys.demo)
        isLoading = false

        applySettingsToRing()
        ring.onSyncFinished = { [weak self] aggregates in
            self?.applyRing(aggregates)
        }
        ringSubscription = ring.objectWillChange.sink { [weak self] _ in
            Task { @MainActor in
                self?.objectWillChange.send()
            }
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

    private func applyRing(_ aggregates: [RingAggregate]) {
        guard !aggregates.isEmpty else { return }
        if isDemo {
            logs = [:]
            isDemo = false
            persistDemo()
        }
        for aggregate in aggregates {
            var log = logs[aggregate.day] ?? DailyLog(day: aggregate.day)
            if let value = aggregate.sleepMinutes { log.sleepMinutes = value }
            if let value = aggregate.deepSleepMinutes { log.deepSleepMinutes = value }
            if let value = aggregate.steps { log.steps = value }
            if let value = aggregate.restingHeartRate { log.restingHeartRate = value }
            if let value = aggregate.hrv { log.hrv = value }
            if let value = aggregate.spo2 { log.spo2 = value }
            if let value = aggregate.skinTempC { log.skinTempC = value }
            if let value = aggregate.stress { log.stress = value }
            log.updatedAt = Date()
            logs[aggregate.day] = log.sanitized()
        }
        persistLogs()
    }

    // MARK: - Logs

    func log(for day: String) -> DailyLog? {
        logs[day]
    }

    var todayLog: DailyLog? {
        logs[DayKey.todayKey()]
    }

    func saveLog(_ log: DailyLog) {
        let clean = log.sanitized()
        if clean.hasData {
            logs[clean.day] = clean
        } else {
            logs.removeValue(forKey: clean.day)
        }
        persistLogs()
    }

    func deleteLog(day: String) {
        logs.removeValue(forKey: day)
        persistLogs()
    }

    func clearAllLogs() {
        logs = [:]
        if isDemo {
            isDemo = false
            persistDemo()
        }
        persistLogs()
    }

    // MARK: - Demo data

    func loadDemo() {
        if !settings.onboarded { settings.onboarded = true }
        logs = DemoData.logs()
        isDemo = true
        persistDemo()
        persistLogs()
    }

    func clearDemo() {
        guard isDemo else { return }
        logs = [:]
        isDemo = false
        persistDemo()
        persistLogs()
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
        let backup = BackupFile(settings: settings, logs: logs)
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

    // MARK: - Persistence

    private func persistSettings() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: Keys.settings)
        }
    }

    private func persistLogs() {
        if let data = try? JSONEncoder().encode(logs) {
            UserDefaults.standard.set(data, forKey: Keys.logs)
        }
    }

    private func persistDemo() {
        UserDefaults.standard.set(isDemo, forKey: Keys.demo)
    }
}
