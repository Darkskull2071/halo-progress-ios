import Foundation

enum SharedConstants {
    static let appGroup = "group.com.darkskull2071.haloprogress"
    static let widgetDataKey = "haloProgress.widgetData.v1"
}

struct WidgetData: Codable {
    var sleepPct: Double?
    var stepsPct: Double?
    var recoveryPct: Double?
    var overall: Int
    var sleepText: String
    var stepsText: String
    var recoveryText: String
    var updatedAt: Date

    static func load() -> WidgetData? {
        guard let defaults = UserDefaults(suiteName: SharedConstants.appGroup),
              let data = defaults.data(forKey: SharedConstants.widgetDataKey) else { return nil }
        return try? JSONDecoder().decode(WidgetData.self, from: data)
    }

    func save() {
        guard let defaults = UserDefaults(suiteName: SharedConstants.appGroup),
              let data = try? JSONEncoder().encode(self) else { return }
        defaults.set(data, forKey: SharedConstants.widgetDataKey)
    }
}
