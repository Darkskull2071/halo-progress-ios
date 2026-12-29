import Foundation
import WatchConnectivity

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

@MainActor
final class WatchSyncManager: NSObject, ObservableObject {
    static let shared = WatchSyncManager()
    private override init() { super.init() }

    func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    func send(_ data: WatchData) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        do {
            let encoded = try JSONEncoder().encode(data)
            try session.updateApplicationContext(["watchData": encoded])
        } catch {
        }
    }
}

extension WatchSyncManager: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }
}
