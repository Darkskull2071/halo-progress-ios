import Foundation
import HealthKit

@MainActor
final class HealthKitManager: ObservableObject {
    private let store = HKHealthStore()
    private let readTypes: Set<HKObjectType> = {
        var types: Set<HKObjectType> = []
        if let t = HKObjectType.quantityType(forIdentifier: .stepCount) { types.insert(t) }
        if let t = HKObjectType.quantityType(forIdentifier: .heartRate) { types.insert(t) }
        if let t = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) { types.insert(t) }
        return types
    }()

    private let shareTypes: Set<HKSampleType> = {
        var types: Set<HKSampleType> = []
        if let t = HKQuantityType.quantityType(forIdentifier: .dietaryWater) { types.insert(t) }
        if let t = HKQuantityType.quantityType(forIdentifier: .bodyMass) { types.insert(t) }
        types.insert(HKObjectType.workoutType())
        return types
    }()

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    func requestAuthorization() async -> Bool {
        guard isAvailable else { return false }
        do {
            try await store.requestAuthorization(toShare: [], read: readTypes)
            return true
        } catch {
            return false
        }
    }

    func requestWriteAuthorization() async -> Bool {
        guard isAvailable else { return false }
        do {
            try await store.requestAuthorization(toShare: shareTypes, read: readTypes)
            return true
        } catch {
            return false
        }
    }

    func fetchTodaySteps() async -> Int? {
        guard let type = HKQuantityType.quantityType(forIdentifier: .stepCount) else { return nil }
        let start = Calendar.current.startOfDay(for: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        return await withCheckedContinuation { cont in
            let q = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, result, _ in
                let value = result?.sumQuantity()?.doubleValue(for: .count())
                cont.resume(returning: value.map { Int($0) })
            }
            store.execute(q)
        }
    }

    func fetchLastNightSleepMinutes() async -> Int? {
        guard let type = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) else { return nil }
        let end = Date()
        let start = Calendar.current.date(byAdding: .day, value: -1, to: end) ?? end
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        return await withCheckedContinuation { cont in
            let q = HKSampleQuery(sampleType: type, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, _ in
                guard let samples = samples as? [HKCategorySample] else { cont.resume(returning: nil); return }
                let asleep = samples.filter { $0.value == HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue ||
                    $0.value == HKCategoryValueSleepAnalysis.asleepCore.rawValue ||
                    $0.value == HKCategoryValueSleepAnalysis.asleepDeep.rawValue ||
                    $0.value == HKCategoryValueSleepAnalysis.asleepREM.rawValue }
                let minutes = asleep.reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) / 60.0 }
                cont.resume(returning: minutes > 0 ? Int(minutes) : nil)
            }
            store.execute(q)
        }
    }

    func fetchRestingHeartRate() async -> Int? {
        guard let type = HKQuantityType.quantityType(forIdentifier: .heartRate) else { return nil }
        let end = Date()
        let start = Calendar.current.date(byAdding: .day, value: -1, to: end) ?? end
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
        return await withCheckedContinuation { cont in
            let q = HKSampleQuery(sampleType: type, predicate: predicate, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                guard let s = samples?.first as? HKQuantitySample else { cont.resume(returning: nil); return }
                let bpm = s.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
                cont.resume(returning: Int(bpm))
            }
            store.execute(q)
        }
    }

    func saveWater(glasses: Int) async -> Bool {
        guard let type = HKQuantityType.quantityType(forIdentifier: .dietaryWater) else { return false }
        let quantity = HKQuantity(unit: .literUnit(with: .milli), doubleValue: Double(glasses) * 250.0)
        let sample = HKQuantitySample(type: type, quantity: quantity, start: Date(), end: Date())
        do {
            try await store.save(sample)
            return true
        } catch {
            return false
        }
    }

    func saveWeight(kg: Int) async -> Bool {
        guard let type = HKQuantityType.quantityType(forIdentifier: .bodyMass) else { return false }
        let quantity = HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: Double(kg))
        let sample = HKQuantitySample(type: type, quantity: quantity, start: Date(), end: Date())
        do {
            try await store.save(sample)
            return true
        } catch {
            return false
        }
    }

    func saveWorkout(activityType: HKWorkoutActivityType, durationMinutes: Int, startDate: Date = Date()) async -> Bool {
        let end = startDate.addingTimeInterval(TimeInterval(durationMinutes * 60))
        let config = HKWorkoutConfiguration()
        config.activityType = activityType
        let builder = HKWorkoutBuilder(healthStore: store, configuration: config, device: nil)
        do {
            try await builder.beginCollection(at: startDate)
            try await builder.endCollection(at: end)
            _ = try await builder.finishWorkout()
            return true
        } catch {
            return false
        }
    }
}
