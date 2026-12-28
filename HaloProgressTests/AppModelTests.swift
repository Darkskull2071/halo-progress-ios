import XCTest
@testable import HaloProgress

@MainActor
final class AppModelTests: XCTestCase {
    private func makeDefaults() -> (defaults: UserDefaults, suite: String) {
        let suite = "HaloProgressTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return (defaults, suite)
    }

    func testSavedLogsSurviveSampleModeEditsAndClear() {
        let store = makeDefaults()
        defer { store.defaults.removePersistentDomain(forName: store.suite) }

        let model = AppModel(defaults: store.defaults)
        let day = DayKey.todayKey()
        var real = DailyLog(day: day)
        real.steps = 4321
        real.note = "My real log"
        model.saveLog(real)
        XCTAssertEqual(model.log(for: day)?.steps, 4321)

        model.loadDemo()
        XCTAssertTrue(model.isDemo)
        XCTAssertEqual(model.logs.count, 21)

        // Editing, deleting, or clearing while sample data is shown must not touch real logs.
        model.deleteLog(day: day)
        var edited = DailyLog(day: day)
        edited.steps = 9999
        edited.note = "Sample edit"
        model.saveLog(edited)
        model.clearAllLogs()

        model.clearDemo()
        XCTAssertFalse(model.isDemo)
        XCTAssertEqual(model.log(for: day)?.steps, 4321)
        XCTAssertEqual(model.log(for: day)?.note, "My real log")
        XCTAssertEqual(model.logs.count, 1)

        let reloaded = AppModel(defaults: store.defaults)
        XCTAssertFalse(reloaded.isDemo)
        XCTAssertEqual(reloaded.log(for: day)?.steps, 4321)
    }

    func testBackupExportUsesRealLogsWhileSampleDataIsShown() throws {
        let store = makeDefaults()
        defer { store.defaults.removePersistentDomain(forName: store.suite) }

        let model = AppModel(defaults: store.defaults)
        let day = DayKey.todayKey()
        var real = DailyLog(day: day)
        real.hrv = 55
        real.note = "Real reading"
        model.saveLog(real)
        model.loadDemo()

        let url = try XCTUnwrap(model.exportBackupURL())
        defer { try? FileManager.default.removeItem(at: url) }
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let backup = try decoder.decode(BackupFile.self, from: data)
        XCTAssertEqual(backup.logs.count, 1)
        XCTAssertEqual(backup.logs[day]?.hrv, 55)
        XCTAssertEqual(backup.logs[day]?.note, "Real reading")
    }

    func testSyncResultExitsSampleModeAndMergesIntoRealLogs() {
        let store = makeDefaults()
        defer { store.defaults.removePersistentDomain(forName: store.suite) }

        let model = AppModel(defaults: store.defaults)
        let day = DayKey.todayKey()
        var real = DailyLog(day: day)
        real.note = "Keep this note"
        real.steps = 1000
        model.saveLog(real)
        model.loadDemo()
        XCTAssertTrue(model.isDemo)

        // RingBLEManager calls this closure when a history pass finishes.
        var aggregate = RingAggregate(day: day)
        aggregate.steps = 7654
        aggregate.hrv = 61
        model.ring.onSyncFinished?([aggregate])

        XCTAssertFalse(model.isDemo)
        XCTAssertEqual(model.log(for: day)?.note, "Keep this note")
        XCTAssertEqual(model.log(for: day)?.steps, 7654)
        XCTAssertEqual(model.log(for: day)?.hrv, 61)
        XCTAssertNil(model.log(for: DayKey.adding(days: -1, to: day)), "Sample days must not leak into real logs.")
    }
}
