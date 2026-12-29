import SwiftUI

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
    var temperatureUnit: String = "celsius"
    var hasSignedIn: Bool = false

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
        case onboarded, coachConsentGiven, temperatureUnit, hasSignedIn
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
        temperatureUnit = try c.decodeIfPresent(String.self, forKey: .temperatureUnit) ?? "celsius"
        hasSignedIn = try c.decodeIfPresent(Bool.self, forKey: .hasSignedIn) ?? false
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
        try c.encode(temperatureUnit, forKey: .temperatureUnit)
        try c.encode(hasSignedIn, forKey: .hasSignedIn)
    }
}
