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

    func scheduleBedtime(hour: Int, minute: Int, enabled: Bool) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["bedtime.reminder"])
        guard enabled else { return }
        let content = UNMutableNotificationContent()
        content.title = "Time to wind down"
        content.body = "Aim for your sleep goal tonight."
        content.sound = .default
        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let request = UNNotificationRequest(identifier: "bedtime.reminder", content: content, trigger: trigger)
        center.add(request)
    }

    func scheduleMoveReminder(hour: Int, minute: Int, enabled: Bool) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["move.reminder"])
        guard enabled else { return }
        let content = UNMutableNotificationContent()
        content.title = "Keep moving"
        content.body = "Check your step progress today."
        content.sound = .default
        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let request = UNNotificationRequest(identifier: "move.reminder", content: content, trigger: trigger)
        center.add(request)
    }
}