import Foundation
import Combine
import CoreBluetooth

struct RingConfiguration: Equatable {
    var profile = RingProfile()
    var stepGoal = 8000
    var hrEnabled = true
    var hrIntervalMinutes = 30
    var spo2Enabled = true
}

struct DiscoveredRing: Identifiable, Equatable {
    let id: UUID
    var name: String
    var rssi: Int
    var isLikelyRing: Bool
}

enum RingConnectionState: Equatable {
    case idle
    case scanning
    case connecting
    case connected
    case reconnecting
    case failed(String)

    var isConnected: Bool {
        if case .connected = self { return true }
        return false
    }

    var label: String {
        switch self {
        case .idle: return "Not connected"
        case .scanning: return "Scanning…"
        case .connecting: return "Connecting…"
        case .connected: return "Connected"
        case .reconnecting: return "Reconnecting…"
        case .failed(let message): return message
        }
    }
}

// MARK: - Accumulator

/// Collects decoded history records keyed by record time, then builds one value set per day.
/// Keys make repeated frames safe: a replay replaces the same record and never doubles a day.
struct RingAccumulator {
    private struct DaySteps {
        var day: String
        var steps: Int
    }

    private struct DaySleep {
        var day: String
        var asleep: Int
        var deep: Int
    }

    private struct DayInt {
        var day: String
        var value: Int
    }

    private struct DayDouble {
        var day: String
        var value: Double
    }

    private var sport: [UInt32: DaySteps] = [:]
    private var sleep: [UInt32: DaySleep] = [:]
    private var heartRate: [UInt32: DayInt] = [:]
    private var hrv: [UInt32: DayDouble] = [:]
    private var spo2: [UInt32: DayDouble] = [:]
    private var temperature: [UInt32: DayDouble] = [:]
    private var stress: [UInt32: DayInt] = [:]

    private static let earliest: Date = Date(timeIntervalSince1970: 1_577_836_800) // 2020-01-01

    private static func validDate(_ unix: UInt32, now: Date) -> Date? {
        let date = Date(timeIntervalSince1970: TimeInterval(unix))
        guard date >= earliest, date <= now.addingTimeInterval(2 * 86_400) else { return nil }
        return date
    }

    mutating func reset() {
        sport.removeAll()
        sleep.removeAll()
        heartRate.removeAll()
        hrv.removeAll()
        spo2.removeAll()
        temperature.removeAll()
        stress.removeAll()
    }

    mutating func addSteps(start: UInt32, steps: Int, now: Date = Date()) {
        guard let date = Self.validDate(start, now: now), steps > 0, steps <= 50_000 else { return }
        sport[start] = DaySteps(day: DayKey.key(from: date), steps: steps)
    }

    mutating func addSleep(start: UInt32, stages: [SleepStage], now: Date = Date()) {
        guard let startDate = Self.validDate(start, now: now), !stages.isEmpty, stages.count <= 1440 else { return }
        let asleep = stages.filter { $0 != .awake }.count
        let deep = stages.filter { $0 == .deep }.count
        guard asleep > 0, deep <= asleep else { return }
        let endDate = startDate.addingTimeInterval(Double(stages.count) * 60)
        guard endDate <= now.addingTimeInterval(2 * 86_400) else { return }
        sleep[start] = DaySleep(day: DayKey.key(from: endDate), asleep: asleep, deep: deep)
    }

    mutating func addHeartRate(bpm: Int, timestamp: UInt32, now: Date = Date()) {
        guard let date = Self.validDate(timestamp, now: now), bpm >= 30, bpm <= 200 else { return }
        heartRate[timestamp] = DayInt(day: DayKey.key(from: date), value: bpm)
    }

    mutating func addHRV(value: Double, timestamp: UInt32, now: Date = Date()) {
        guard let date = Self.validDate(timestamp, now: now), value >= 5, value <= 300 else { return }
        hrv[timestamp] = DayDouble(day: DayKey.key(from: date), value: value)
    }

    mutating func addSpO2(value: Double, timestamp: UInt32, now: Date = Date()) {
        guard let date = Self.validDate(timestamp, now: now), value >= 80, value <= 100 else { return }
        spo2[timestamp] = DayDouble(day: DayKey.key(from: date), value: value)
    }

    mutating func addTemperature(celsius: Double, timestamp: UInt32, now: Date = Date()) {
        guard let date = Self.validDate(timestamp, now: now), celsius >= 28, celsius <= 43 else { return }
        temperature[timestamp] = DayDouble(day: DayKey.key(from: date), value: celsius)
    }

    mutating func addStress(value: Int, timestamp: UInt32, now: Date = Date()) {
        guard let date = Self.validDate(timestamp, now: now), value >= 1, value <= 100 else { return }
        stress[timestamp] = DayInt(day: DayKey.key(from: date), value: value)
    }

    func aggregates() -> [RingAggregate] {
        var days: Set<String> = []
        var stepsByDay: [String: Int] = [:]
        for record in sport.values {
            stepsByDay[record.day, default: 0] += record.steps
            days.insert(record.day)
        }

        var sleepByDay: [String: (asleep: Int, deep: Int)] = [:]
        for record in sleep.values {
            var current = sleepByDay[record.day] ?? (0, 0)
            current.asleep += record.asleep
            current.deep += record.deep
            sleepByDay[record.day] = current
            days.insert(record.day)
        }

        var hrByDay: [String: [Int]] = [:]
        for record in heartRate.values {
            hrByDay[record.day, default: []].append(record.value)
            days.insert(record.day)
        }

        var hrvByDay: [String: [Double]] = [:]
        for record in hrv.values {
            hrvByDay[record.day, default: []].append(record.value)
            days.insert(record.day)
        }

        var spo2ByDay: [String: [Double]] = [:]
        for record in spo2.values {
            spo2ByDay[record.day, default: []].append(record.value)
            days.insert(record.day)
        }

        var tempByDay: [String: [Double]] = [:]
        for record in temperature.values {
            tempByDay[record.day, default: []].append(record.value)
            days.insert(record.day)
        }

        var stressByDay: [String: [Int]] = [:]
        for record in stress.values {
            stressByDay[record.day, default: []].append(record.value)
            days.insert(record.day)
        }

        var output: [RingAggregate] = []
        for day in days.sorted() {
            var aggregate = RingAggregate(day: day)
            if let steps = stepsByDay[day] {
                aggregate.steps = min(200_000, steps)
            }
            if let value = sleepByDay[day] {
                let asleep = min(1440, value.asleep)
                aggregate.sleepMinutes = asleep
                aggregate.deepSleepMinutes = min(asleep, value.deep)
            }
            if let values = hrByDay[day], !values.isEmpty {
                let sorted = values.sorted()
                if sorted.count >= 5 {
                    aggregate.restingHeartRate = sorted[sorted.count / 10]
                } else {
                    let average = Double(values.reduce(0, +)) / Double(values.count)
                    aggregate.restingHeartRate = Int(average.rounded())
                }
            }
            if let values = hrvByDay[day], !values.isEmpty {
                let average = values.reduce(0, +) / Double(values.count)
                aggregate.hrv = Int(average.rounded())
            }
            if let values = spo2ByDay[day], !values.isEmpty {
                let average = values.reduce(0, +) / Double(values.count)
                aggregate.spo2 = (average * 10).rounded() / 10
            }
            if let values = tempByDay[day], !values.isEmpty {
                let average = values.reduce(0, +) / Double(values.count)
                aggregate.skinTempC = (average * 10).rounded() / 10
            }
            if let values = stressByDay[day], !values.isEmpty {
                let average = Double(values.reduce(0, +)) / Double(values.count)
                aggregate.stress = Int(average.rounded())
            }
            if aggregate.hasAnyValue {
                output.append(aggregate)
            }
        }
        return output
    }
}

// MARK: - Bluetooth manager

@MainActor
final class RingBLEManager: NSObject, ObservableObject {
    @Published private(set) var state: RingConnectionState = .idle
    @Published private(set) var discovered: [DiscoveredRing] = []
    @Published private(set) var isBluetoothOn = false
    @Published private(set) var batteryPercent: Int?
    @Published private(set) var firmwareVersion: String?
    @Published private(set) var lastSyncDate: Date?
    @Published private(set) var syncStage: String?
    @Published private(set) var lastError: String?
    @Published private(set) var lastHeartRate: Int?
    @Published private(set) var liveHeartRate: Int?
    @Published private(set) var isMeasuringHeartRate = false
    @Published private(set) var connectedName: String?

    var configuration = RingConfiguration() {
        didSet {
            if oldValue != configuration { pushConfiguration() }
        }
    }

    /// Called on the main actor after a history pass finishes.
    var onSyncFinished: (([RingAggregate]) -> Void)?
    /// Called on the main actor after a requested live heart-rate reading arrives.
    var onLiveHeartRate: ((Int, Date) -> Void)?

    private enum Keys {
        static let lastRing = "haloProgress.ring.lastIdentifier"
        static let lastName = "haloProgress.ring.lastName"
        static let hasPaired = "haloProgress.ring.hasPaired"
    }

    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var discoveredPeripherals: [UUID: CBPeripheral] = [:]
    private var notifyCharacteristic: CBCharacteristic?
    private var writeCharacteristic: CBCharacteristic?
    private var ready = false
    private var autoReconnect = false
    private var manualDisconnect = false
    private var pendingScan = false
    private var pendingReconnect = false
    private var reconnectAttempts = 0

    private var scanStopTask: Task<Void, Never>?
    private var reconnectTask: Task<Void, Never>?
    private var writeTimeoutTask: Task<Void, Never>?
    private var measurementTask: Task<Void, Never>?
    private var forgetTask: Task<Void, Never>?

    private var encoder = RingEncoder()
    private let packetizer = RingPacketizer()
    private let assembler = RingFrameAssembler()
    private let decoder = RingDecoder()
    private var accumulator = RingAccumulator()

    private var writeQueue: [Data] = []
    private var writeInFlight = false

    private var historyQueue: [UInt8] = []
    private var historyType: UInt8?
    private var historySettleTask: Task<Void, Never>?
    private var historyStallTask: Task<Void, Never>?

    private static let historyCatalog: [UInt8] = [
        RingDataType.historySteps,
        RingDataType.sleep,
        RingDataType.historyHeartRate,
        RingDataType.historySpO2,
        RingDataType.historyHRV,
        RingDataType.historyTemperature,
        RingDataType.historyStress,
    ]

    var hasSavedRing: Bool {
        UserDefaults.standard.string(forKey: Keys.lastRing) != nil
    }

    var savedRingName: String {
        UserDefaults.standard.string(forKey: Keys.lastName) ?? "Halo ring"
    }

    override init() {
        super.init()
        connectedName = UserDefaults.standard.string(forKey: Keys.lastName)
    }

    // MARK: - App lifecycle

    /// Call when the app starts. It only turns Bluetooth on when a ring was connected before.
    func prepareOnLaunch() {
        guard hasSavedRing else { return }
        activateCentral()
        pendingReconnect = true
        if central?.state == .poweredOn {
            pendingReconnect = false
            connectSavedRing()
        }
    }

    /// Call when the app comes back to the foreground.
    func onForeground() {
        if hasSavedRing, !manualDisconnect, state == .idle || state == .reconnecting {
            reconnect()
        } else if state == .connected, ready, historyType == nil,
                    (lastSyncDate == nil || Date().timeIntervalSince(lastSyncDate ?? .distantPast) > 120) {
            syncNow()
        }
    }

    // MARK: - Scanning

    func startScanning() {
        manualDisconnect = false
        // A scan for a new ring must win over any pending auto-reconnect to the old one.
        autoReconnect = false
        pendingReconnect = false
        cancelReconnect()
        if (state == .connecting || state == .reconnecting), let peripheral {
            central?.cancelPeripheralConnection(peripheral)
            self.peripheral = nil
        }
        lastError = nil
        activateCentral()
        guard let central else { return }
        switch central.state {
        case .poweredOn:
            beginScan()
        case .poweredOff:
            isBluetoothOn = false
            lastError = "Bluetooth is off. Turn Bluetooth on to connect your ring."
        case .unauthorized:
            isBluetoothOn = false
            lastError = "Bluetooth permission is off. Allow Bluetooth for Halo Progress in iPhone Settings."
        case .unsupported:
            lastError = "This iPhone does not support Bluetooth."
        default:
            pendingScan = true
        }
    }

    func stopScanning() {
        scanStopTask?.cancel()
        scanStopTask = nil
        pendingScan = false
        central?.stopScan()
        if state == .scanning { state = .idle }
    }

    private func beginScan() {
        guard let central, central.state == .poweredOn else { return }
        cancelReconnect()
        pendingReconnect = false
        isBluetoothOn = true
        pendingScan = false
        discovered = []
        discoveredPeripherals = [:]
        lastError = nil
        state = .scanning
        central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
        scanStopTask?.cancel()
        scanStopTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 20_000_000_000)
            guard let self, !Task.isCancelled else { return }
            if self.state == .scanning { self.stopScanning() }
        }
    }

    func connect(to ring: DiscoveredRing) {
        guard let central, central.state == .poweredOn else {
            lastError = "Bluetooth is not ready yet. Try again in a moment."
            return
        }
        guard let target = discoveredPeripherals[ring.id] else {
            lastError = "That ring is no longer nearby. Scan again."
            return
        }
        stopScanning()
        connect(peripheral: target, name: ring.name)
    }

    /// Reconnect to the ring this app used before.
    func reconnect() {
        guard hasSavedRing else { return }
        manualDisconnect = false
        activateCentral()
        pendingReconnect = true
        if central?.state == .poweredOn {
            pendingReconnect = false
            connectSavedRing()
        }
    }

    private func connectSavedRing() {
        guard let central, central.state == .poweredOn else {
            pendingReconnect = true
            return
        }
        guard let idString = UserDefaults.standard.string(forKey: Keys.lastRing),
              let id = UUID(uuidString: idString) else {
            pendingReconnect = false
            state = .idle
            return
        }
        guard let target = central.retrievePeripherals(withIdentifiers: [id]).first else {
            pendingReconnect = false
            UserDefaults.standard.removeObject(forKey: Keys.lastRing)
            state = .idle
            lastError = "Your saved ring is not known to this iPhone anymore. Scan for it to connect again."
            return
        }
        connect(peripheral: target, name: connectedName)
    }

    private func connect(peripheral target: CBPeripheral, name: String?) {
        cancelReconnect()
        scanStopTask?.cancel()
        scanStopTask = nil
        central?.stopScan()
        autoReconnect = true
        manualDisconnect = false
        lastError = nil
        reconnectAttempts = 0

        if let old = peripheral, old.identifier != target.identifier || old.state != .disconnected {
            central?.cancelPeripheralConnection(old)
        }
        finishPartialSync()
        resetLinkState()
        peripheral = target
        target.delegate = self
        state = .connecting
        if let name, !name.isEmpty {
            connectedName = name
            UserDefaults.standard.set(name, forKey: Keys.lastName)
        }
        central?.connect(target, options: nil)
    }

    private func activateCentral() {
        if central == nil {
            central = CBCentralManager(delegate: self, queue: nil)
        }
    }

    // MARK: - User actions

    func disconnect() {
        manualDisconnect = true
        autoReconnect = false
        pendingReconnect = false
        pendingScan = false
        cancelReconnect()
        scanStopTask?.cancel()
        scanStopTask = nil
        central?.stopScan()
        if let peripheral {
            central?.cancelPeripheralConnection(peripheral)
        }
        finishPartialSync()
        resetLinkState()
        peripheral = nil
        state = .idle
    }

    func forget() {
        manualDisconnect = false
        autoReconnect = false
        pendingReconnect = false
        pendingScan = false
        cancelReconnect()
        forgetTask?.cancel()
        if ready, peripheral != nil {
            send(encoder.unbind())
            forgetTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 800_000_000)
                guard let self, !Task.isCancelled else { return }
                self.finishForget()
            }
        } else {
            finishForget()
        }
    }

    private func finishForget() {
        central?.stopScan()
        if let peripheral {
            central?.cancelPeripheralConnection(peripheral)
        }
        peripheral = nil
        resetLinkState()
        autoReconnect = false
        UserDefaults.standard.removeObject(forKey: Keys.lastRing)
        UserDefaults.standard.removeObject(forKey: Keys.lastName)
        UserDefaults.standard.removeObject(forKey: Keys.hasPaired)
        connectedName = nil
        batteryPercent = nil
        firmwareVersion = nil
        lastSyncDate = nil
        lastError = nil
        lastHeartRate = nil
        liveHeartRate = nil
        syncStage = nil
        state = .idle
    }

    /// Ask the ring for stored history. Does nothing when the ring is not ready.
    func syncNow() {
        guard ready, state == .connected else { return }
        guard historyType == nil else { return }
        lastError = nil
        accumulator.reset()
        startHistory()
    }

    func findRing() {
        guard ready else { return }
        send(encoder.findDevice())
    }

    func measureHeartRate() {
        guard ready, !isMeasuringHeartRate else { return }
        isMeasuringHeartRate = true
        liveHeartRate = nil
        send(encoder.realHeartRate(on: true))
        measurementTask?.cancel()
        measurementTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 30_000_000_000)
            guard let self, !Task.isCancelled else { return }
            self.isMeasuringHeartRate = false
            self.send(self.encoder.realHeartRate(on: false))
        }
    }

    // MARK: - Startup and settings

    private func runStartup() {
        let firstPair = !UserDefaults.standard.bool(forKey: Keys.hasPaired)
        send(encoder.startupBundle(
            profile: configuration.profile,
            goalSteps: configuration.stepGoal,
            firstPair: firstPair
        ))
        UserDefaults.standard.set(true, forKey: Keys.hasPaired)
        send(encoder.autoMonitoring(
            hrEnabled: configuration.hrEnabled,
            intervalMinutes: configuration.hrIntervalMinutes,
            spo2Enabled: configuration.spo2Enabled
        ))
        send(encoder.request(RingDataType.deviceInfo))
        send(encoder.request(RingDataType.battery))
        accumulator.reset()
        startHistory()
    }

    private func pushConfiguration() {
        guard ready, state == .connected else { return }
        send(encoder.setGoal(steps: configuration.stepGoal))
        send(encoder.autoMonitoring(
            hrEnabled: configuration.hrEnabled,
            intervalMinutes: configuration.hrIntervalMinutes,
            spo2Enabled: configuration.spo2Enabled
        ))
    }

    // MARK: - History pager

    private func startHistory() {
        guard historyType == nil else { return }
        historyQueue = Self.historyCatalog
        advanceHistory()
    }

    private func advanceHistory() {
        cancelHistoryTimers()
        guard !historyQueue.isEmpty else {
            historyType = nil
            syncStage = nil
            finishSync()
            return
        }
        let type = historyQueue.removeFirst()
        historyType = type
        syncStage = "Syncing \(Self.historyLabel(type))…"
        send(encoder.request(type))
        historyStallTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard let self, !Task.isCancelled else { return }
            self.advanceHistory()
        }
    }

    private func historyNoteReceived(_ dataType: UInt8) {
        guard let current = historyType, dataType == current else { return }
        historyStallTask?.cancel()
        historyStallTask = nil
        historySettleTask?.cancel()
        historySettleTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard let self, !Task.isCancelled else { return }
            self.advanceHistory()
        }
    }

    private func cancelHistoryTimers() {
        historySettleTask?.cancel()
        historySettleTask = nil
        historyStallTask?.cancel()
        historyStallTask = nil
    }

    private func cancelHistory() {
        cancelHistoryTimers()
        historyQueue.removeAll()
        historyType = nil
        syncStage = nil
    }

    private func finishSync() {
        cancelHistory()
        flushAccumulator(alwaysNotify: true)
    }

    /// Save what arrived before a disconnect or Bluetooth loss, so a partial sync is not lost.
    private func finishPartialSync() {
        guard historyType != nil else { return }
        cancelHistory()
        flushAccumulator(alwaysNotify: false)
    }

    private func flushAccumulator(alwaysNotify: Bool) {
        let aggregates = accumulator.aggregates()
        accumulator.reset()
        guard alwaysNotify || !aggregates.isEmpty else { return }
        lastSyncDate = Date()
        syncStage = nil
        onSyncFinished?(aggregates)
    }

    private static func historyLabel(_ type: UInt8) -> String {
        switch type {
        case RingDataType.historySteps: return "activity"
        case RingDataType.sleep: return "sleep"
        case RingDataType.historyHeartRate: return "heart rate"
        case RingDataType.historySpO2: return "blood oxygen"
        case RingDataType.historyHRV: return "HRV"
        case RingDataType.historyTemperature: return "temperature"
        case RingDataType.historyStress: return "stress"
        default: return "readings"
        }
    }

    // MARK: - Writes

    private func send(_ frame: RingFrame) {
        writeQueue.append(contentsOf: packetizer.packets(for: frame))
        pumpWrites()
    }

    private func pumpWrites() {
        guard ready,
              let peripheral,
              let writeChar = writeCharacteristic,
              !writeQueue.isEmpty else { return }

        // Prefer acknowledged writes if the ring offers them; use write-without-response only when it is the only option.
        let usesWithoutResponse = !writeChar.properties.contains(.write)

        if usesWithoutResponse {
            while !writeQueue.isEmpty, peripheral.canSendWriteWithoutResponse {
                let packet = writeQueue.removeFirst()
                peripheral.writeValue(packet, for: writeChar, type: .withoutResponse)
            }
            return
        }

        guard !writeInFlight else { return }
        let packet = writeQueue.removeFirst()
        writeInFlight = true
        peripheral.writeValue(packet, for: writeChar, type: .withResponse)
        writeTimeoutTask?.cancel()
        writeTimeoutTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard let self, !Task.isCancelled else { return }
            self.handleWriteTimeout()
        }
    }

    private func handleWriteTimeout() {
        guard writeInFlight else { return }
        writeInFlight = false
        if let peripheral {
            central?.cancelPeripheralConnection(peripheral)
        }
    }

    // MARK: - Inbound data

    private func handleNotification(_ data: Data) {
        guard let frame = assembler.append(data) else { return }

        // ACK the ring before decoding so the ring can move to its next frame.
        if frame.cmdType != .ack, frame.dataType != RingDataType.noAckData {
            writeQueue.append(packetizer.ack(dataType: frame.dataType, seq: frame.seq, devType: frame.devType))
            pumpWrites()
        }
        if frame.cmdType == .send || frame.cmdType == .sendNoAck {
            historyNoteReceived(frame.dataType)
        }
        for event in decoder.decode(frame) {
            handle(event)
        }
    }

    private func handle(_ event: RingDataEvent) {
        switch event {
        case .ack:
            break
        case .battery(let percent):
            batteryPercent = clampInt(percent, 0, 100)
        case .firmware(let version):
            firmwareVersion = version
        case .steps(let start, let steps, _):
            accumulator.addSteps(start: unix(start), steps: steps)
        case .sleep(let start, let stages):
            accumulator.addSleep(start: unix(start), stages: stages)
        case .heartRate(let bpm, let timestamp):
            accumulator.addHeartRate(bpm: bpm, timestamp: unix(timestamp))
        case .liveHeartRate(let bpm, let timestamp):
            handleLiveHeartRate(bpm, at: timestamp)
        case .spo2(let value, let timestamp):
            accumulator.addSpO2(value: value, timestamp: unix(timestamp))
        case .liveSpO2(let value, let timestamp):
            accumulator.addSpO2(value: value, timestamp: unix(timestamp))
        case .hrv(let value, let timestamp):
            accumulator.addHRV(value: value, timestamp: unix(timestamp))
        case .temperature(let celsius, let timestamp):
            accumulator.addTemperature(celsius: celsius, timestamp: unix(timestamp))
        case .stress(let value, let timestamp):
            accumulator.addStress(value: value, timestamp: unix(timestamp))
        case .heartRateComplete, .unknown:
            break
        }
    }

    private func handleLiveHeartRate(_ bpm: Int, at date: Date) {
        guard bpm >= 30, bpm <= 220 else { return }
        lastHeartRate = bpm
        if isMeasuringHeartRate {
            liveHeartRate = bpm
            isMeasuringHeartRate = false
            measurementTask?.cancel()
            measurementTask = nil
            send(encoder.realHeartRate(on: false))
            onLiveHeartRate?(bpm, date)
        }
    }

    private func unix(_ date: Date) -> UInt32 {
        UInt32(clamping: Int64(date.timeIntervalSince1970))
    }

    // MARK: - Link helpers

    private func resetLinkState() {
        ready = false
        writeQueue.removeAll()
        writeInFlight = false
        writeTimeoutTask?.cancel()
        writeTimeoutTask = nil
        notifyCharacteristic = nil
        writeCharacteristic = nil
        assembler.reset()
        cancelHistory()
        measurementTask?.cancel()
        measurementTask = nil
        isMeasuringHeartRate = false
        liveHeartRate = nil
    }

    private func cancelReconnect() {
        reconnectTask?.cancel()
        reconnectTask = nil
    }

    private func scheduleReconnect() {
        cancelReconnect()
        guard autoReconnect, state != .scanning else { return }
        reconnectAttempts += 1
        let delay = min(8, 2 + reconnectAttempts)
        reconnectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay) * 1_000_000_000)
            guard let self, !Task.isCancelled, self.autoReconnect else { return }
            guard let central = self.central, central.state == .poweredOn else { return }
            guard let target = self.peripheral else {
                self.state = .idle
                return
            }
            self.state = .reconnecting
            central.connect(target, options: nil)
        }
    }

    private func failLink(_ message: String) {
        autoReconnect = false
        pendingReconnect = false
        lastError = message
        state = .failed(message)
        if let peripheral {
            central?.cancelPeripheralConnection(peripheral)
        }
    }

    private func handleCentralState(_ cbState: CBManagerState) {
        isBluetoothOn = (cbState == .poweredOn)
        switch cbState {
        case .poweredOn:
            if pendingScan {
                pendingScan = false
                beginScan()
            } else if pendingReconnect {
                pendingReconnect = false
                connectSavedRing()
            }
        case .poweredOff, .unauthorized, .unsupported:
            pendingScan = false
            pendingReconnect = false
            cancelReconnect()
            scanStopTask?.cancel()
            scanStopTask = nil
            finishPartialSync()
            resetLinkState()
            peripheral = nil
            pendingReconnect = hasSavedRing && !manualDisconnect
            state = .idle
            if cbState == .poweredOff {
                lastError = "Bluetooth is off. Turn Bluetooth on to connect your ring."
            } else if cbState == .unauthorized {
                lastError = "Bluetooth permission is off. Allow Bluetooth for Halo Progress in iPhone Settings."
            } else {
                lastError = "This iPhone does not support Bluetooth."
            }
        default:
            break
        }
    }

    private func handleDiscover(
        _ peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi: Int
    ) {
        guard state == .scanning else { return }
        let advertisedName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        let rawName = (advertisedName?.isEmpty == false ? advertisedName : nil) ?? peripheral.name
        let name = rawName?.isEmpty == false ? rawName : nil
        let services = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        let manufacturer = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data
        let likely = looksLikeRing(name: name, services: services, manufacturerData: manufacturer)
        guard let displayName = name ?? (likely ? "Halo ring" : nil) else { return }

        discoveredPeripherals[peripheral.identifier] = peripheral
        let ring = DiscoveredRing(
            id: peripheral.identifier,
            name: displayName,
            rssi: rssi,
            isLikelyRing: likely
        )
        if let index = discovered.firstIndex(where: { $0.id == ring.id }) {
            discovered[index] = ring
        } else {
            discovered.append(ring)
        }
        discovered.sort { a, b in
            if a.isLikelyRing != b.isLikelyRing { return a.isLikelyRing }
            return a.rssi > b.rssi
        }
    }

    private func looksLikeRing(name: String?, services: [CBUUID], manufacturerData: Data?) -> Bool {
        let serviceID = RingUUID.service.uuidString.uppercased()
        if services.contains(where: {
            let value = $0.uuidString.uppercased()
            return value == serviceID || value == "F618"
        }) {
            return true
        }
        if let manufacturerData, manufacturerData.count >= 2 {
            let prefix = [UInt8](manufacturerData.prefix(2))
            if prefix == RingUUID.manufacturerPrefix { return true }
        }
        if let upper = name?.uppercased(), upper.contains("TK18") || upper.contains("HALO") ||
            upper.contains("LUCK") || upper.contains("RING") {
            return true
        }
        return false
    }

    private func handleConnected(_ peripheral: CBPeripheral) {
        guard self.peripheral?.identifier == peripheral.identifier else { return }
        central?.stopScan()
        scanStopTask?.cancel()
        scanStopTask = nil
        reconnectAttempts = 0
        peripheral.delegate = self
        state = .connecting
        lastError = nil
        UserDefaults.standard.set(peripheral.identifier.uuidString, forKey: Keys.lastRing)
        if connectedName == nil {
            connectedName = peripheral.name ?? "Halo ring"
            UserDefaults.standard.set(connectedName, forKey: Keys.lastName)
        }
        peripheral.discoverServices([RingUUID.service])
    }

    private func handleDiscoverServices(_ peripheral: CBPeripheral, error: Error?) {
        if let error {
            failLink("Could not read the ring's services: \(error.localizedDescription)")
            return
        }
        guard let service = peripheral.services?.first(where: { $0.uuid == RingUUID.service }) else {
            failLink("This device does not offer the LuckRing ring service. Pick your Halo ring, or try again when it is awake.")
            return
        }
        peripheral.discoverCharacteristics([RingUUID.notify, RingUUID.write], for: service)
    }

    private func handleDiscoverCharacteristics(
        _ peripheral: CBPeripheral,
        service: CBService,
        error: Error?
    ) {
        if let error {
            failLink("Could not read the ring's channels: \(error.localizedDescription)")
            return
        }
        for characteristic in service.characteristics ?? [] {
            if characteristic.uuid == RingUUID.notify { notifyCharacteristic = characteristic }
            if characteristic.uuid == RingUUID.write { writeCharacteristic = characteristic }
        }
        guard let notify = notifyCharacteristic, writeCharacteristic != nil else {
            failLink("This ring did not offer the Bluetooth channels Halo Progress needs.")
            return
        }
        peripheral.setNotifyValue(true, for: notify)
    }

    private func handleNotifyState(
        _ peripheral: CBPeripheral,
        characteristic: CBCharacteristic,
        error: Error?
    ) {
        if let error {
            failLink("Could not turn on ring updates: \(error.localizedDescription)")
            return
        }
        guard characteristic.uuid == RingUUID.notify, characteristic.isNotifying else { return }
        ready = true
        reconnectAttempts = 0
        state = .connected
        lastError = nil
        assembler.reset()
        runStartup()
    }

    private func handleValue(
        _ peripheral: CBPeripheral,
        characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard error == nil,
              characteristic.uuid == RingUUID.notify,
              let data = characteristic.value else { return }
        handleNotification(data)
    }

    private func handleWrite(
        _ peripheral: CBPeripheral,
        characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard characteristic.uuid == RingUUID.write else { return }
        writeInFlight = false
        writeTimeoutTask?.cancel()
        writeTimeoutTask = nil
        if let error {
            lastError = error.localizedDescription
        }
        pumpWrites()
    }

    private func handleFailToConnect(_ target: CBPeripheral, error: Error?) {
        guard self.peripheral?.identifier == target.identifier else { return }
        lastError = error?.localizedDescription ?? "Could not connect to the ring."
        if autoReconnect {
            state = .reconnecting
            scheduleReconnect()
        } else {
            let message = lastError ?? "Could not connect to the ring."
            state = .failed(message)
            self.peripheral = nil
        }
    }

    private func handleDisconnected(_ peripheral: CBPeripheral, error: Error?) {
        guard self.peripheral?.identifier == peripheral.identifier else { return }
        let wasFailed: Bool
        if case .failed(_) = state { wasFailed = true } else { wasFailed = false }
        finishPartialSync()
        resetLinkState()
        if autoReconnect {
            state = .reconnecting
            scheduleReconnect()
        } else {
            if !wasFailed { state = .idle }
            self.peripheral = nil
        }
    }
}

// MARK: - CoreBluetooth delegates

extension RingBLEManager: CBCentralManagerDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        MainActor.assumeIsolated {
            self.handleCentralState(central.state)
        }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        MainActor.assumeIsolated {
            self.handleDiscover(peripheral, advertisementData: advertisementData, rssi: RSSI.intValue)
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        MainActor.assumeIsolated {
            self.handleConnected(peripheral)
        }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: Error?
    ) {
        MainActor.assumeIsolated {
            self.handleFailToConnect(peripheral, error: error)
        }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: Error?
    ) {
        MainActor.assumeIsolated {
            self.handleDisconnected(peripheral, error: error)
        }
    }
}

extension RingBLEManager: CBPeripheralDelegate {
    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        MainActor.assumeIsolated {
            self.handleDiscoverServices(peripheral, error: error)
        }
    }

    nonisolated func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        MainActor.assumeIsolated {
            self.handleDiscoverCharacteristics(peripheral, service: service, error: error)
        }
    }

    nonisolated func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateNotificationStateFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        MainActor.assumeIsolated {
            self.handleNotifyState(peripheral, characteristic: characteristic, error: error)
        }
    }

    nonisolated func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        MainActor.assumeIsolated {
            self.handleValue(peripheral, characteristic: characteristic, error: error)
        }
    }

    nonisolated func peripheral(
        _ peripheral: CBPeripheral,
        didWriteValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        MainActor.assumeIsolated {
            self.handleWrite(peripheral, characteristic: characteristic, error: error)
        }
    }

    nonisolated func peripheralIsReady(toSendWriteWithoutResponse peripheral: CBPeripheral) {
        MainActor.assumeIsolated {
            self.pumpWrites()
        }
    }
}
