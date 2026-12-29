import Foundation
import WatchConnectivity
import Combine

@MainActor
final class WatchSessionManager: NSObject, ObservableObject {
    static let shared = WatchSessionManager()
    @Published var data: WatchData?
    private override init() { super.init() }

    func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
        if let ctx = session.applicationContext["watchData"] as? Data,
           let decoded = try? JSONDecoder().decode(WatchData.self, from: ctx) {
            data = decoded
        }
    }
}

extension WatchSessionManager: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        if let d = applicationContext["watchData"] as? Data,
           let decoded = try? JSONDecoder().decode(WatchData.self, from: d) {
            Task { @MainActor in
                WatchSessionManager.shared.data = decoded
            }
        }
    }
}
