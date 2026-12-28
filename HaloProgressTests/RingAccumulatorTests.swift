import XCTest
@testable import HaloProgress

final class RingAccumulatorTests: XCTestCase {
    private func noonToday() -> Date {
        Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: Date()) ?? Date()
    }

    private func unix(_ date: Date) -> UInt32 {
        UInt32(max(0, date.timeIntervalSince1970))
    }

    func testStepsAreSummedAndReplaysDoNotDoubleCount() {
        let noon = noonToday()
        let now = noon.addingTimeInterval(2 * 3600)
        let start = unix(noon)
        var accumulator = RingAccumulator()

        accumulator.addSteps(start: start, steps: 1200, now: now)
        accumulator.addSteps(start: start, steps: 1200, now: now)
        accumulator.addSteps(start: start + 1800, steps: 800, now: now)

        let aggregates = accumulator.aggregates()
        XCTAssertEqual(aggregates.count, 1)
        XCTAssertEqual(aggregates.first?.steps, 2000)
    }

    func testSleepUsesWakeDayAndCountsStages() {
        let noon = noonToday()
        let now = noon.addingTimeInterval(8 * 3600)
        let start = unix(noon)
        let stages = [SleepStage](repeating: .light, count: 60) + [SleepStage](repeating: .deep, count: 30)
        var accumulator = RingAccumulator()

        accumulator.addSleep(start: start, stages: stages, now: now)

        let aggregates = accumulator.aggregates()
        XCTAssertEqual(aggregates.count, 1)
        let expectedDay = DayKey.key(from: noon.addingTimeInterval(90 * 60))
        XCTAssertEqual(aggregates.first?.day, expectedDay)
        XCTAssertEqual(aggregates.first?.sleepMinutes, 90)
        XCTAssertEqual(aggregates.first?.deepSleepMinutes, 30)
        XCTAssertNil(aggregates.first?.steps)
    }

    func testDailyVitalsAveragesAndRestingHeartRate() {
        let noon = noonToday()
        let now = noon.addingTimeInterval(8 * 3600)
        let start = unix(noon)
        var accumulator = RingAccumulator()

        let heartRates = [55, 61, 70, 52, 66, 58, 90, 60, 64, 59]
        for (index, bpm) in heartRates.enumerated() {
            accumulator.addHeartRate(bpm: bpm, timestamp: start + UInt32(index * 60), now: now)
        }
        accumulator.addHRV(value: 40, timestamp: start, now: now)
        accumulator.addHRV(value: 50, timestamp: start + 60, now: now)
        accumulator.addSpO2(value: 97, timestamp: start, now: now)
        accumulator.addSpO2(value: 98, timestamp: start + 60, now: now)
        accumulator.addTemperature(celsius: 36.4, timestamp: start, now: now)
        accumulator.addTemperature(celsius: 36.6, timestamp: start + 60, now: now)
        accumulator.addStress(value: 30, timestamp: start, now: now)
        accumulator.addStress(value: 40, timestamp: start + 60, now: now)

        let aggregate = accumulator.aggregates().first
        // Sorted heart rates: 52, 55, 58, 59, 60, 61, 64, 66, 70, 90. Index count / 10 = 1 -> 55.
        XCTAssertEqual(aggregate?.restingHeartRate, 55)
        XCTAssertEqual(aggregate?.hrv, 45)
        XCTAssertEqual(aggregate?.spo2 ?? 0, 97.5, accuracy: 0.001)
        XCTAssertEqual(aggregate?.skinTempC ?? 0, 36.5, accuracy: 0.001)
        XCTAssertEqual(aggregate?.stress, 35)
    }

    func testOutOfRangeReadingsAreIgnored() {
        let now = Date()
        let start = unix(now.addingTimeInterval(-3600))
        var accumulator = RingAccumulator()

        accumulator.addHeartRate(bpm: 10, timestamp: start, now: now)
        accumulator.addHeartRate(bpm: 250, timestamp: start, now: now)
        accumulator.addSpO2(value: 50, timestamp: start, now: now)
        accumulator.addHRV(value: 2, timestamp: start, now: now)
        accumulator.addStress(value: 0, timestamp: start, now: now)
        accumulator.addSteps(start: 12345, steps: 100, now: now)
        accumulator.addSleep(start: start, stages: [], now: now)

        XCTAssertTrue(accumulator.aggregates().isEmpty)
    }

    func testResetClearsAllReadings() {
        let now = Date()
        let start = unix(now.addingTimeInterval(-3600))
        var accumulator = RingAccumulator()
        accumulator.addSteps(start: start, steps: 500, now: now)
        XCTAssertFalse(accumulator.aggregates().isEmpty)

        accumulator.reset()
        XCTAssertTrue(accumulator.aggregates().isEmpty)
    }
}
