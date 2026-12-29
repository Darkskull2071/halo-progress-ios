import Foundation
import UserNotifications

@MainActor
final class NotificationManager {
    static let shared = NotificationManager()
    private init() {}

    func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        } catch {
            return false
        }
    }

    func scheduleDailySummary(sleepMinutes: Int?, recoveryScore: Int?) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["daily.summary"])
        let content = UNMutableNotificationContent()
        content.title = "Your morning summary"
        var body = "Open Halo Progress to see your recovery."
        if let sleep = sleepMinutes { body = "You slept \(sleep / 60)h \(sleep % 60)m. " }
        if let score = recoveryScore { body += "Recovery score: \(score)/100." }
        content.body = body
        content.sound = .default

        var comps = DateComponents()
        comps.hour = 8
        comps.minute = 0
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let request = UNNotificationRequest(identifier: "daily.summary", content: content, trigger: trigger)
        center.add(request)
    }
}