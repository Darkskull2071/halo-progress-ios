import Foundation

struct WatchData: Codable {
    var sleepPct: Double?
    var stepsPct: Double?
    var recoveryPct: Double?
    var overall: Int
    var sleepText: String
    var stepsText: String
    var recoveryText: String
    var waterCurrent: Int
    var waterGoal: Int
    var updatedAt: Date
}
