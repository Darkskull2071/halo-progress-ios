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

    func sanitized() -> UserSettings {
        var copy = self
        copy.name = String(name.prefix(40))
        copy.sleepGoalHours = min(12, max(5, (sleepGoalHours * 2).rounded() / 2))
        copy.stepGoal = clampInt((stepGoal / 100) * 100, 1000, 100000)
        copy.age = clampInt(age, 13, 100)
        copy.heightCm = clampInt(heightCm, 120, 230)
        copy.weightKg = clampInt(weightKg, 35, 250)
        copy.hrIntervalMinutes = clampInt(hrIntervalMinutes, 5, 120)
        return copy
    }
}
