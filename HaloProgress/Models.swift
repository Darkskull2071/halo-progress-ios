import Foundation

// MARK: - Day keys

enum DayKey {
    private static let keyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static let longFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US")
        f.timeZone = .current
        f.dateFormat = "EEEE, MMMM d"
        return f
    }()

    private static let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US")
        f.timeZone = .current
        f.dateFormat = "MMMM yyyy"
        return f
    }()

    private static let shortMonthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US")
        f.timeZone = .current
        f.dateFormat = "MMM"
        return f
    }()

    private static let weekdayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US")
        f.timeZone = .current
        f.dateFormat = "EEE"
        return f
    }()

    static func key(from date: Date) -> String {
        keyFormatter.string(from: date)
    }

    static func todayKey(_ date: Date = Date()) -> String {
        key(from: date)
    }

    static func date(from key: String) -> Date? {
        keyFormatter.date(from: key)
    }

    static func adding(days: Int, to key: String) -> String {
        guard let base = date(from: key) else { return key }
        let next = Calendar.current.date(byAdding: .day, value: days, to: base) ?? base
        return self.key(from: next)
    }

    static func lastNDays(_ count: Int, endingAt key: String) -> [String] {
        guard count > 0 else { return [] }
        return (0..<count).reversed().map { adding(days: -$0, to: key) }
    }

    static func longLabel(for key: String) -> String {
        guard let date = date(from: key) else { return key }
        return longFormatter.string(from: date)
    }

    static func monthLabel(for key: String) -> String {
        guard let date = date(from: key) else { return key }
        return monthFormatter.string(from: date)
    }

    static func shortMonth(for key: String) -> String {
        guard let date = date(from: key) else { return "" }
        return shortMonthFormatter.string(from: date).uppercased()
    }

    static func weekday(for key: String) -> String {
        guard let date = date(from: key) else { return "" }
        return weekdayFormatter.string(from: date).uppercased()
    }

    static func dayNumber(for key: String) -> String {
        guard let date = date(from: key) else { return "" }
        return String(Calendar.current.component(.day, from: date))
    }

    static func greeting(for date: Date = Date()) -> String {
        let hour = Calendar.current.component(.hour, from: date)
        if hour < 12 { return "Good morning" }
        if hour < 18 { return "Good afternoon" }
        return "Good evening"
    }
}

// MARK: - Formatting

func formatSleep(_ minutes: Int?) -> String {
    guard let minutes else { return "—" }
    let total = max(0, minutes)
    let hours = total / 60
    let mins = total % 60
    if hours == 0 { return "\(mins)m" }
    if mins == 0 { return "\(hours)h" }
    return "\(hours)h \(mins)m"
}

func formatSteps(_ steps: Int?) -> String {
    guard let steps else { return "—" }
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.locale = Locale(identifier: "en_US")
    return f.string(from: NSNumber(value: steps)) ?? String(steps)
}

func formatSleepGoal(_ hours: Double) -> String {
    let h = Int(hours)
    let m = Int(((hours - Double(h)) * 60).rounded())
    if m == 0 { return "\(h)h" }
    return "\(h)h \(m)m"
}

func clampInt(_ value: Int, _ low: Int, _ high: Int) -> Int {
    min(high, max(low, value))
}

// MARK: - Logs and settings

struct DailyLog: Codable, Equatable, Identifiable {
    var day: String
    var sleepMinutes: Int?
    var deepSleepMinutes: Int?
    var steps: Int?
    var restingHeartRate: Int?
    var hrv: Int?
    var spo2: Double?
    var skinTempC: Double?
    var stress: Int?
    var waterGlasses: Int?
    var weightKg: Int?
    var note: String = ""
    var updatedAt: Date = Date()

    var id: String { day }

    init(day: String) {
        self.day = day
    }

    var hasData: Bool {
        sleepMinutes != nil || deepSleepMinutes != nil || steps != nil ||
        restingHeartRate != nil || hrv != nil || spo2 != nil ||
        skinTempC != nil || stress != nil || waterGlasses != nil || weightKg != nil || !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func sanitized() -> DailyLog {
        var copy = self
        copy.sleepMinutes = sleepMinutes.map { clampInt($0, 0, 1440) }
        copy.deepSleepMinutes = deepSleepMinutes.map { clampInt($0, 0, 1440) }
        copy.steps = steps.map { clampInt($0, 0, 200000) }
        copy.restingHeartRate = restingHeartRate.map { clampInt($0, 20, 250) }
        copy.hrv = hrv.map { clampInt($0, 1, 400) }
        copy.spo2 = spo2.map { min(100, max(50, $0)) }
        copy.skinTempC = skinTempC.map { min(45, max(25, $0)) }
        copy.stress = stress.map { clampInt($0, 1, 100) }
        copy.waterGlasses = waterGlasses.map { clampInt($0, 0, 30) }
        copy.weightKg = weightKg.map { clampInt($0, 35, 250) }
        copy.note = String(note.prefix(280))
        return copy
    }
}

enum RingSex: Int, Codable, CaseIterable, Identifiable {
    case female = 0
    case male = 1
    case other = 2

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .female: return "Female"
        case .male: return "Male"
        case .other: return "Other"
        }
    }
}

struct UserSettings: Codable, Equatable {
    var name: String = ""
    var sleepGoalHours: Double = 8.0
    var stepGoal: Int = 8000
    var age: Int = 30
    var sex: RingSex = .other
    var heightCm: Int = 170
    var weightKg: Int = 70
    var hrMonitoringEnabled: Bool = true
    var hrIntervalMinutes: Int = 30
    var spo2MonitoringEnabled: Bool = true
    var onboarded: Bool = false
    var coachConsentGiven: Bool = false
    var healthWriteConsentGiven: Bool = false
    var hasSignedIn: Bool = false
    var temperatureUnit: String = "celsius"
    var waterGoalGlasses: Int = 8
    var bedtimeReminderEnabled: Bool = false
    var bedtimeHour: Int = 22
    var bedtimeMinute: Int = 0
    var moveReminderEnabled: Bool = false
    var moveHour: Int = 12
    var moveMinute: Int = 0
    var darkMode: String = "system"

    var usesFahrenheit: Bool { temperatureUnit == "fahrenheit" }

    func temperatureDisplay(_ celsius: Double) -> String {
        if usesFahrenheit {
            return "\(formatDecimal(celsius * 9.0 / 5.0 + 32.0))°F"
        }
        return "\(formatDecimal(celsius))°C"
    }

    enum CodingKeys: String, CodingKey {
        case name, sleepGoalHours, stepGoal, age, sex, heightCm, weightKg
        case hrMonitoringEnabled, hrIntervalMinutes, spo2MonitoringEnabled
        case onboarded, coachConsentGiven, healthWriteConsentGiven, temperatureUnit, hasSignedIn
        case waterGoalGlasses, bedtimeReminderEnabled, bedtimeHour, bedtimeMinute
        case moveReminderEnabled, moveHour, moveMinute, darkMode
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        sleepGoalHours = try c.decodeIfPresent(Double.self, forKey: .sleepGoalHours) ?? 8.0
        stepGoal = try c.decodeIfPresent(Int.self, forKey: .stepGoal) ?? 8000
        age = try c.decodeIfPresent(Int.self, forKey: .age) ?? 30
        sex = try c.decodeIfPresent(RingSex.self, forKey: .sex) ?? .other
        heightCm = try c.decodeIfPresent(Int.self, forKey: .heightCm) ?? 170
        weightKg = try c.decodeIfPresent(Int.self, forKey: .weightKg) ?? 70
        hrMonitoringEnabled = try c.decodeIfPresent(Bool.self, forKey: .hrMonitoringEnabled) ?? true
        hrIntervalMinutes = try c.decodeIfPresent(Int.self, forKey: .hrIntervalMinutes) ?? 30
        spo2MonitoringEnabled = try c.decodeIfPresent(Bool.self, forKey: .spo2MonitoringEnabled) ?? true
        onboarded = try c.decodeIfPresent(Bool.self, forKey: .onboarded) ?? false
        coachConsentGiven = try c.decodeIfPresent(Bool.self, forKey: .coachConsentGiven) ?? false
        healthWriteConsentGiven = try c.decodeIfPresent(Bool.self, forKey: .healthWriteConsentGiven) ?? false
        temperatureUnit = try c.decodeIfPresent(String.self, forKey: .temperatureUnit) ?? "celsius"
        hasSignedIn = try c.decodeIfPresent(Bool.self, forKey: .hasSignedIn) ?? false
        waterGoalGlasses = try c.decodeIfPresent(Int.self, forKey: .waterGoalGlasses) ?? 8
        bedtimeReminderEnabled = try c.decodeIfPresent(Bool.self, forKey: .bedtimeReminderEnabled) ?? false
        bedtimeHour = try c.decodeIfPresent(Int.self, forKey: .bedtimeHour) ?? 22
        bedtimeMinute = try c.decodeIfPresent(Int.self, forKey: .bedtimeMinute) ?? 0
        moveReminderEnabled = try c.decodeIfPresent(Bool.self, forKey: .moveReminderEnabled) ?? false
        moveHour = try c.decodeIfPresent(Int.self, forKey: .moveHour) ?? 12
        moveMinute = try c.decodeIfPresent(Int.self, forKey: .moveMinute) ?? 0
        darkMode = try c.decodeIfPresent(String.self, forKey: .darkMode) ?? "system"
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encode(sleepGoalHours, forKey: .sleepGoalHours)
        try c.encode(stepGoal, forKey: .stepGoal)
        try c.encode(age, forKey: .age)
        try c.encode(sex, forKey: .sex)
        try c.encode(heightCm, forKey: .heightCm)
        try c.encode(weightKg, forKey: .weightKg)
        try c.encode(hrMonitoringEnabled, forKey: .hrMonitoringEnabled)
        try c.encode(hrIntervalMinutes, forKey: .hrIntervalMinutes)
        try c.encode(spo2MonitoringEnabled, forKey: .spo2MonitoringEnabled)
        try c.encode(onboarded, forKey: .onboarded)
        try c.encode(coachConsentGiven, forKey: .coachConsentGiven)
        try c.encode(healthWriteConsentGiven, forKey: .healthWriteConsentGiven)
        try c.encode(temperatureUnit, forKey: .temperatureUnit)
        try c.encode(hasSignedIn, forKey: .hasSignedIn)
        try c.encode(waterGoalGlasses, forKey: .waterGoalGlasses)
        try c.encode(bedtimeReminderEnabled, forKey: .bedtimeReminderEnabled)
        try c.encode(bedtimeHour, forKey: .bedtimeHour)
        try c.encode(bedtimeMinute, forKey: .bedtimeMinute)
        try c.encode(moveReminderEnabled, forKey: .moveReminderEnabled)
        try c.encode(moveHour, forKey: .moveHour)
        try c.encode(moveMinute, forKey: .moveMinute)
        try c.encode(darkMode, forKey: .darkMode)
    }

    func sanitized() -> UserSettings {
        var copy = self
        copy.name = String(name.prefix(40))
        copy.sleepGoalHours = min(12, max(5, (sleepGoalHours * 2).rounded() / 2))
        copy.stepGoal = clampInt((stepGoal / 100) * 100, 1000, 100000)
        copy.age = clampInt(age, 13, 100)
        copy.heightCm = clampInt(heightCm, 120, 230)
        copy.weightKg = clampInt(weightKg, 35, 250)
        copy.hrIntervalMinutes = clampInt(hrIntervalMinutes, 5, 120)
        copy.waterGoalGlasses = clampInt(waterGoalGlasses, 1, 30)
        copy.bedtimeHour = clampInt(bedtimeHour, 0, 23)
        copy.bedtimeMinute = clampInt(bedtimeMinute, 0, 59)
        copy.moveHour = clampInt(moveHour, 0, 23)
        copy.moveMinute = clampInt(moveMinute, 0, 59)
        return copy
    }
}

// MARK: - Ring data

struct RingAggregate: Equatable {
    var day: String
    var sleepMinutes: Int?
    var deepSleepMinutes: Int?
    var steps: Int?
    var restingHeartRate: Int?
    var hrv: Int?
    var spo2: Double?
    var skinTempC: Double?
    var stress: Int?

    var hasAnyValue: Bool {
        sleepMinutes != nil || deepSleepMinutes != nil || steps != nil ||
        restingHeartRate != nil || hrv != nil || spo2 != nil ||
        skinTempC != nil || stress != nil
    }
}

enum SleepStage {
    case light
    case deep
    case awake
}

struct MonthGroup: Identifiable {
    let id: String
    let month: String
    let days: [String]
}

struct EditorTarget: Identifiable {
    let day: String
    var id: String { day }
}

// MARK: - Backup

struct BackupFile: Codable {
    var version: Int = 1
    var exportedAt: Date = Date()
    var settings: UserSettings
    var logs: [String: DailyLog]
}

// MARK: - Demo data

enum DemoData {
    private static let sleepHours: [Double] = [
        7.8, 7.4, 6.9, 8.1, 8.3, 7.6, 6.5, 7.9, 8.2, 7.3, 6.8, 7.7, 8.0, 6.6, 7.5, 8.4, 7.9, 6.9,
        7.2, 8.1, 7.7,
    ]
    private static let steps: [Int] = [
        8210, 9430, 6120, 10480, 8730, 5980, 7340, 11250, 9640, 7890, 5420, 6890, 10120, 8340, 9210,
        6350, 7560, 8960, 10840, 6720, 6940,
    ]
    private static let restingHR: [Int] = [
        57, 56, 59, 55, 55, 58, 60, 56, 54, 57, 60, 58, 55, 59, 56, 59, 58, 57, 54, 58, 57,
    ]
    private static let hrvValues: [Int] = [
        62, 66, 54, 69, 72, 58, 50, 64, 73, 60, 51, 59, 68, 55, 63, 52, 57, 61, 70, 56, 62,
    ]
    private static let stressValues: [Int] = [
        32, 28, 41, 25, 24, 35, 47, 30, 23, 34, 44, 36, 27, 39, 31, 43, 37, 33, 26, 40, 30,
    ]
    private static let notes: [Int: String] = [
        4: "Early night. Woke up before my alarm.",
        10: "Long walk after lunch.",
        11: "Busy day, but I got outside.",
        18: "Easy day. Walked after dinner.",
    ]

    static func logs(today: String = DayKey.todayKey()) -> [String: DailyLog] {
        let keys = DayKey.lastNDays(sleepHours.count, endingAt: today)
        var result: [String: DailyLog] = [:]
        for (index, day) in keys.enumerated() {
            var log = DailyLog(day: day)
            let totalSleep = Int((sleepHours[index] * 60).rounded())
            log.sleepMinutes = totalSleep
            log.deepSleepMinutes = Int((Double(totalSleep) * 0.23).rounded())
            log.steps = steps[index]
            log.restingHeartRate = restingHR[index]
            log.hrv = hrvValues[index]
            log.spo2 = 97.0 + Double(index % 3) * 0.3
            log.skinTempC = 36.3 + Double(index % 5) * 0.1
            log.stress = stressValues[index]
            log.note = notes[index] ?? ""
            log.updatedAt = Date()
            result[day] = log
        }
        return result
    }
}

// MARK: - Progress helpers

struct RingProgress {
    let sleepPct: Double?
    let stepsPct: Double?
    let recoveryPct: Double?
    let overall: Int
}

enum ProgressMath {
    static func recoveryScore(for log: DailyLog?, sleepGoalHours: Double) -> Int? {
        guard let log else { return nil }
        var score = 60.0
        var hasInput = false
        if let hrv = log.hrv {
            hasInput = true
            if hrv >= 50 { score += 14 }
            else if hrv >= 35 { score += 5 }
            else if hrv >= 20 { score -= 5 }
            else { score -= 12 }
        }
        if let rhr = log.restingHeartRate {
            hasInput = true
            if rhr <= 60 { score += 10 }
            else if rhr <= 70 { score += 2 }
            else if rhr <= 80 { score -= 8 }
            else { score -= 14 }
        }
        if let sleep = log.sleepMinutes {
            hasInput = true
            let goal = sleepGoalHours * 60
            if Double(sleep) >= goal { score += 14 }
            else if Double(sleep) >= goal * 0.85 { score += 5 }
            else if Double(sleep) < goal * 0.65 { score -= 10 }
        }
        guard hasInput else { return nil }
        return clampInt(Int(score.rounded()), 0, 100)
    }

    static func progress(for log: DailyLog?, goals: UserSettings) -> RingProgress {
        let sleepGoal = goals.sleepGoalHours * 60
        let sleepPct: Double? = log?.sleepMinutes.map { min(1, max(0, Double($0) / sleepGoal)) }
        let stepsPct: Double? = log?.steps.map { min(1, max(0, Double($0) / Double(max(1, goals.stepGoal)))) }
        let recovery = recoveryScore(for: log, sleepGoalHours: goals.sleepGoalHours)
        let recoveryPct: Double? = recovery.map { min(1, max(0, Double($0) / 100)) }
        if log == nil {
            return RingProgress(sleepPct: nil, stepsPct: nil, recoveryPct: nil, overall: 0)
        }
        let values = [sleepPct, stepsPct, recoveryPct].compactMap { $0 }
        let overall = values.isEmpty ? 0 : Int(((values.reduce(0, +) / Double(values.count)) * 100).rounded())
        return RingProgress(sleepPct: sleepPct, stepsPct: stepsPct, recoveryPct: recoveryPct, overall: overall)
    }

    static func streak(logs: [String: DailyLog], today: String = DayKey.todayKey()) -> Int {
        var cursor = today
        if logs[cursor]?.hasData != true {
            cursor = DayKey.adding(days: -1, to: cursor)
        }
        var count = 0
        while logs[cursor]?.hasData == true {
            count += 1
            cursor = DayKey.adding(days: -1, to: cursor)
        }
        return count
    }
}
