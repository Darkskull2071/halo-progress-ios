import XCTest
@testable import HaloProgress

final class ProgressMathTests: XCTestCase {
    func testProgressCapsAtGoalAndAveragesRings() {
        var log = DailyLog(day: DayKey.todayKey())
        log.sleepMinutes = 600
        log.steps = 4000
        log.hrv = 60
        log.restingHeartRate = 55

        let progress = ProgressMath.progress(for: log, goals: UserSettings())
        XCTAssertEqual(progress.sleepPct ?? 0, 1, accuracy: 0.0001)
        XCTAssertEqual(progress.stepsPct ?? 0, 0.5, accuracy: 0.0001)
        XCTAssertEqual(progress.recoveryPct ?? 0, 0.98, accuracy: 0.0001)
        XCTAssertEqual(progress.overall, 83)
    }

    func testProgressWithoutLogIsEmpty() {
        let progress = ProgressMath.progress(for: nil, goals: UserSettings())
        XCTAssertNil(progress.sleepPct)
        XCTAssertNil(progress.stepsPct)
        XCTAssertNil(progress.recoveryPct)
        XCTAssertEqual(progress.overall, 0)
    }

    func testRecoveryScoreNeedsAtLeastOneInput() {
        var noteOnly = DailyLog(day: DayKey.todayKey())
        noteOnly.note = "Felt good today"
        XCTAssertNil(ProgressMath.recoveryScore(for: noteOnly, sleepGoalHours: 8))
        XCTAssertNil(ProgressMath.recoveryScore(for: nil, sleepGoalHours: 8))
    }

    func testRecoveryScoreRisesAndFallsWithSigns() {
        var strong = DailyLog(day: DayKey.todayKey())
        strong.hrv = 60
        strong.restingHeartRate = 55
        strong.sleepMinutes = 480
        XCTAssertEqual(ProgressMath.recoveryScore(for: strong, sleepGoalHours: 8), 98)

        var weak = DailyLog(day: DayKey.todayKey())
        weak.hrv = 15
        weak.restingHeartRate = 85
        weak.sleepMinutes = 200
        XCTAssertEqual(ProgressMath.recoveryScore(for: weak, sleepGoalHours: 8), 24)
    }

    func testStreakCountsBackFromTodayOrYesterday() {
        let today = DayKey.todayKey()
        let yesterday = DayKey.adding(days: -1, to: today)
        let twoDaysAgo = DayKey.adding(days: -2, to: today)

        var logs: [String: DailyLog] = [:]

        var yesterdayLog = DailyLog(day: yesterday)
        yesterdayLog.steps = 100
        logs[yesterday] = yesterdayLog

        var twoDaysLog = DailyLog(day: twoDaysAgo)
        twoDaysLog.steps = 100
        logs[twoDaysAgo] = twoDaysLog

        var todayLog = DailyLog(day: today)
        todayLog.steps = 100

        // Today is still open, so a streak can start from yesterday.
        XCTAssertEqual(ProgressMath.streak(logs: logs), 2)

        logs[today] = todayLog
        XCTAssertEqual(ProgressMath.streak(logs: logs), 3)

        var older = DailyLog(day: DayKey.adding(days: -4, to: today))
        older.steps = 100
        logs[older.day] = older
        XCTAssertEqual(ProgressMath.streak(logs: logs), 3)

        XCTAssertEqual(ProgressMath.streak(logs: [:]), 0)
    }

    func testSanitizersClampValues() {
        var log = DailyLog(day: "2026-12-28")
        log.sleepMinutes = 5000
        log.steps = -5
        log.hrv = 0
        log.spo2 = 150
        log.skinTempC = 10
        log.stress = 500
        log.note = String(repeating: "a", count: 400)

        let clean = log.sanitized()
        XCTAssertEqual(clean.sleepMinutes, 1440)
        XCTAssertEqual(clean.steps, 0)
        XCTAssertEqual(clean.hrv, 1)
        XCTAssertEqual(clean.spo2, 100)
        XCTAssertEqual(clean.skinTempC, 25)
        XCTAssertEqual(clean.stress, 100)
        XCTAssertEqual(clean.note.count, 280)

        var settings = UserSettings()
        settings.sleepGoalHours = 99
        settings.stepGoal = 5
        settings.age = 200
        settings.heightCm = 10
        settings.weightKg = 500
        settings.hrIntervalMinutes = 1

        let cleanSettings = settings.sanitized()
        XCTAssertEqual(cleanSettings.sleepGoalHours, 12)
        XCTAssertEqual(cleanSettings.stepGoal, 1000)
        XCTAssertEqual(cleanSettings.age, 100)
        XCTAssertEqual(cleanSettings.heightCm, 120)
        XCTAssertEqual(cleanSettings.weightKg, 250)
        XCTAssertEqual(cleanSettings.hrIntervalMinutes, 5)
    }

    func testDemoDataCoversThreeWeeksEndingToday() {
        let logs = DemoData.logs(today: "2026-12-28")
        XCTAssertEqual(logs.count, 21)
        XCTAssertEqual(logs["2026-12-28"]?.hasData, true)
        XCTAssertEqual(logs["2026-12-08"]?.hasData, true)
        XCTAssertNil(logs["2026-12-07"])
    }
}
