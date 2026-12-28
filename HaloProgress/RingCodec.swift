import Foundation

// Protocol encoding and decoding adapted from PulseLoopiOS's LuckRing driver.
// PulseLoopiOS is Copyright Saksham Bhutani and contributors, licensed under CC BY 4.0
// (https://creativecommons.org/licenses/by/4.0/). See ACKNOWLEDGEMENTS.md.

struct RingProfile: Equatable {
    var age: Int = 30
    var heightCm: Int = 170
    var weightKg: Int = 70
    var isMale: Bool = false
}

struct RingEncoder {
    private var seq: UInt8 = 0

    private mutating func nextSeq() -> UInt8 {
        let value = seq
        seq = seq &+ 1
        return value
    }

    private mutating func frame(_ cmdType: RingCmdType, _ dataType: UInt8, _ payload: [UInt8]) -> RingFrame {
        RingFrame(cmdType: cmdType, dataType: dataType, payload: payload, seq: nextSeq())
    }

    /// 9 bytes: user ID, sex, age, height, weight, reserved. The ring's wire sex byte is 0 for male.
    static func userInfoBytes(_ profile: RingProfile) -> [UInt8] {
        var bytes: [UInt8] = [0, 0, 0, 0]
        bytes.append(profile.isMale ? 0 : 1)
        bytes.append(UInt8(clampInt(profile.age, 1, 120)))
        bytes.append(UInt8(clampInt(profile.heightCm, 100, 250)))
        bytes.append(UInt8(clampInt(profile.weightKg, 20, 250)))
        bytes.append(0)
        return bytes
    }

    /// 9 bytes: UTC Unix seconds, timezone offset, display format byte.
    static func timeBytes(date: Date = Date(), timeZone: TimeZone = .current) -> [UInt8] {
        var bytes = RingBytes.le32(UInt32(max(0, date.timeIntervalSince1970)))
        let offset = UInt32(bitPattern: Int32(timeZone.secondsFromGMT(for: date)))
        bytes.append(contentsOf: RingBytes.le32(offset))
        bytes.append(0)
        return bytes
    }

    /// 16 bytes: step goal, distance, calories, sleep, duration.
    static func goalBytes(steps: Int) -> [UInt8] {
        var bytes = RingBytes.le32(UInt32(clampInt(steps, 0, 200000)))
        bytes.append(contentsOf: RingBytes.le32(0))
        bytes.append(contentsOf: RingBytes.le32(0))
        bytes.append(contentsOf: RingBytes.le16(0))
        bytes.append(contentsOf: RingBytes.le16(0))
        return bytes
    }

    /// Startup bundle sent once the notification channel is on.
    mutating func startupBundle(
        profile: RingProfile,
        goalSteps: Int,
        firstPair: Bool,
        date: Date = Date()
    ) -> RingFrame {
        let properties: [RingTLV.Property] = [
            .init(type: RingDataType.userInfo, data: Self.userInfoBytes(profile)),
            .init(type: RingDataType.time, data: Self.timeBytes(date: date)),
            .init(type: RingDataType.callAlarm, data: [1, 0xFF, 0xFF, 0, 0]),
            .init(type: RingDataType.language, data: [0]),
            .init(type: RingDataType.dataSwitch, data: [1]),
            .init(type: RingDataType.goals, data: Self.goalBytes(steps: goalSteps)),
            .init(type: RingDataType.pairFinish, data: [firstPair ? 1 : 0, 0]),
        ]
        return frame(.send, RingDataType.startupBundle, RingTLV.encode(properties))
    }

    /// 8 bytes: auto heart rate on/off, continuous flag, interval in minutes, auto SpO2 flag, padding.
    mutating func autoMonitoring(hrEnabled: Bool, intervalMinutes: Int, spo2Enabled: Bool) -> RingFrame {
        frame(.send, RingDataType.autoMonitoring, [
            hrEnabled ? 1 : 0,
            0,
            UInt8(clampInt(intervalMinutes, 1, 255)),
            spo2Enabled ? 1 : 0,
            0, 0, 0, 0,
        ])
    }

    mutating func request(_ dataType: UInt8) -> RingFrame {
        frame(.request, dataType, [])
    }

    mutating func realHeartRate(on: Bool) -> RingFrame {
        frame(.send, RingDataType.realHeartRate, [on ? 1 : 0])
    }

    mutating func setGoal(steps: Int) -> RingFrame {
        frame(.send, RingDataType.goals, Self.goalBytes(steps: steps))
    }

    mutating func findDevice() -> RingFrame {
        frame(.send, RingDataType.findDevice, [1])
    }

    mutating func unbind() -> RingFrame {
        frame(.send, RingDataType.unbind, [1])
    }
}

enum RingDataEvent {
    case ack(UInt8)
    case battery(Int)
    case firmware(String)
    case steps(start: Date, steps: Int, distanceMeters: Double)
    case sleep(start: Date, stages: [SleepStage])
    case heartRate(bpm: Int, timestamp: Date)
    case liveHeartRate(bpm: Int, timestamp: Date)
    case spo2(value: Double, timestamp: Date)
    case liveSpO2(value: Double, timestamp: Date)
    case hrv(value: Double, timestamp: Date)
    case temperature(celsius: Double, timestamp: Date)
    case stress(value: Int, timestamp: Date)
    case bloodPressure(systolic: Int, diastolic: Int, timestamp: Date)
    case heartRateComplete(Date)
    case unknown(UInt8, Data)
}

struct RingDecoder {
    func decode(_ frame: RingFrame, now: Date = Date()) -> [RingDataEvent] {
        if frame.cmdType == .ack {
            return [.ack(frame.dataType)]
        }
        let payload = frame.payload
        switch frame.dataType {
        case RingDataType.deviceInfo:
            guard payload.count >= 6 else { return [.ack(frame.dataType)] }
            let version = payload[1...5].map { String(Int($0)) }.joined(separator: ".")
            return [.firmware(version)]

        case RingDataType.battery:
            guard let percent = payload.first else { return [.ack(frame.dataType)] }
            return [.battery(Int(percent))]

        case RingDataType.realSteps, RingDataType.historySteps:
            return decodeSteps(payload)

        case RingDataType.sleep:
            return decodeSleep(payload)

        case RingDataType.realHeartRate:
            return decodeLiveHeart(payload, now: now)

        case RingDataType.historyHeartRate:
            return decodeHeartHistory(payload)

        case RingDataType.historySpO2:
            return decodeSpO2History(payload)

        case RingDataType.historyBloodPressure:
            return decodeBloodPressure(payload)

        case RingDataType.historyHRV, RingDataType.realHRV:
            return decodeHRV(payload)

        case RingDataType.realTemperature, RingDataType.historyTemperature:
            return decodeTemperature(payload)

        case RingDataType.realStress, RingDataType.historyStress:
            return decodeStress(payload)

        case RingDataType.settingsSync, RingDataType.pairFinish, RingDataType.functionControl,
             RingDataType.findDevice, RingDataType.unbind:
            return [.ack(frame.dataType)]

        default:
            return [.unknown(frame.dataType, Data(payload))]
        }
    }

    // MARK: - Helpers

    /// [total u16 LE][items u8] followed by records of a fixed or derived width.
    private func records(_ payload: [UInt8], stride: Int?) -> [[UInt8]] {
        guard payload.count >= 3 else { return [] }
        let items = Int(payload[2])
        guard items > 0 else { return [] }
        let body = Array(payload[3...])
        let step = stride ?? (body.count / items)
        guard step > 0 else { return [] }
        var output: [[UInt8]] = []
        var offset = 0
        for _ in 0..<items where offset + step <= body.count {
            output.append(Array(body[offset..<(offset + step)]))
            offset += step
        }
        return output
    }

    private func ringDate(_ record: [UInt8]) -> Date {
        Date(timeIntervalSince1970: TimeInterval(RingBytes.u32(record, 0)))
    }

    private func decodeSteps(_ payload: [UInt8]) -> [RingDataEvent] {
        let items = records(payload, stride: 20)
        guard !items.isEmpty else { return [] }
        return items.map { record in
            .steps(
                start: ringDate(record),
                steps: Int(RingBytes.u32(record, 4)),
                distanceMeters: Double(RingBytes.u24(record, 8))
            )
        }
    }

    private func decodeLiveHeart(_ payload: [UInt8], now: Date) -> [RingDataEvent] {
        let items = records(payload, stride: 5)
        guard !items.isEmpty else { return [.heartRateComplete(now)] }
        return items.map { .liveHeartRate(bpm: Int($0[4]), timestamp: ringDate($0)) }
    }

    private func decodeHeartHistory(_ payload: [UInt8]) -> [RingDataEvent] {
        let items = records(payload, stride: 5)
        return items.map { .heartRate(bpm: Int($0[4]), timestamp: ringDate($0)) }
    }

    private func decodeSpO2History(_ payload: [UInt8]) -> [RingDataEvent] {
        let items = records(payload, stride: 5)
        return items.map { .spo2(value: Double($0[4]), timestamp: ringDate($0)) }
    }

    private func decodeBloodPressure(_ payload: [UInt8]) -> [RingDataEvent] {
        let items = records(payload, stride: 6)
        return items.map {
            .bloodPressure(systolic: Int($0[4]), diastolic: Int($0[5]), timestamp: ringDate($0))
        }
    }

    private func decodeHRV(_ payload: [UInt8]) -> [RingDataEvent] {
        let items = records(payload, stride: 5)
        return items.map { .hrv(value: Double($0[4]), timestamp: ringDate($0)) }
    }

    private func decodeStress(_ payload: [UInt8]) -> [RingDataEvent] {
        let items = records(payload, stride: 5)
        return items.map { .stress(value: Int($0[4]), timestamp: ringDate($0)) }
    }

    private func decodeTemperature(_ payload: [UInt8]) -> [RingDataEvent] {
        let items = records(payload, stride: nil)
        return items.map { record in
            let raw = record.count >= 6 ? RingBytes.u16(record, 4) : Int(record.count > 4 ? record[4] : 0)
            return .temperature(celsius: Double(raw) / 10.0, timestamp: ringDate(record))
        }
    }

    // MARK: - Sleep

    /// Pages of [validCount u8] + 15 × [type u8][time u32 LE].
    private func decodeSleep(_ payload: [UInt8]) -> [RingDataEvent] {
        guard payload.count >= 3 else { return [] }
        let pageCount = Int(payload[2])
        var entries: [(type: UInt8, time: UInt32)] = []
        var offset = 3
        for _ in 0..<pageCount {
            guard offset < payload.count else { break }
            let valid = Int(payload[offset])
            offset += 1
            for slot in 0..<15 {
                guard offset + 5 <= payload.count else { break }
                if slot < valid {
                    entries.append((type: payload[offset], time: RingBytes.u32(payload, offset + 1)))
                }
                offset += 5
            }
        }
        return sleepSessions(from: entries)
    }

    private func sleepSessions(from entries: [(type: UInt8, time: UInt32)]) -> [RingDataEvent] {
        var sessions: [RingDataEvent] = []
        var sessionStart: UInt32?
        var stages: [SleepStage] = []

        func flush() {
            if let start = sessionStart, !stages.isEmpty, stages.count <= 1440 {
                sessions.append(.sleep(
                    start: Date(timeIntervalSince1970: TimeInterval(start)),
                    stages: stages
                ))
            }
            sessionStart = nil
            stages = []
        }

        for index in entries.indices {
            let entry = entries[index]
            if entry.type == 1 { flush() }
            if sessionStart == nil { sessionStart = entry.time }
            if entry.type == 4 {
                flush()
                continue
            }
            guard index + 1 < entries.count else { continue }
            let delta = Int(entries[index + 1].time) - Int(entry.time)
            let minutes = max(0, min(240, delta / 60))
            let stage: SleepStage = entry.type == 2 ? .deep : .light
            stages.append(contentsOf: repeatElement(stage, count: minutes))
        }
        flush()
        return sessions
    }
}
