import XCTest
@testable import HaloProgress

final class RingProtocolTests: XCTestCase {
    // MARK: - Helpers

    private func bytes(_ data: Data) -> [UInt8] {
        [UInt8](data)
    }

    private func le32(_ value: UInt32) -> [UInt8] {
        [
            UInt8(value & 0xFF),
            UInt8((value >> 8) & 0xFF),
            UInt8((value >> 16) & 0xFF),
            UInt8((value >> 24) & 0xFF),
        ]
    }

    private func record(length: Int, parts: [(Int, [UInt8])]) -> [UInt8] {
        var output = [UInt8](repeating: 0, count: length)
        for (offset, value) in parts {
            for (index, byte) in value.enumerated() where offset + index < length {
                output[offset + index] = byte
            }
        }
        return output
    }

    private func envelope(_ records: [[UInt8]]) -> [UInt8] {
        var payload: [UInt8] = [0, 0, UInt8(records.count)]
        for item in records { payload.append(contentsOf: item) }
        let total = payload.count - 2
        payload[0] = UInt8(total & 0xFF)
        payload[1] = UInt8((total >> 8) & 0xFF)
        return payload
    }

    private func tlvProperties(_ payload: [UInt8]) -> [(type: UInt8, data: [UInt8])] {
        guard payload.count >= 3 else { return [] }
        let count = Int(payload[2])
        var index = 3
        var result: [(type: UInt8, data: [UInt8])] = []
        for _ in 0..<count {
            guard index + 3 <= payload.count else { break }
            let length = Int(payload[index]) | (Int(payload[index + 1]) << 8)
            let dataLength = length - 3
            guard dataLength >= 0, index + 3 + dataLength <= payload.count else { break }
            let type = payload[index + 2]
            result.append((type, Array(payload[(index + 3)..<(index + 3 + dataLength)])))
            index += length
        }
        return result
    }

    // MARK: - Packet framing

    func testPacketizerSplitsHeadAndContinuationPages() {
        let payload = (0..<30).map { UInt8($0) }
        let frame = RingFrame(cmdType: .send, dataType: RingDataType.startupBundle, payload: payload, seq: 7, devType: 1)
        let packets = RingPacketizer().packets(for: frame)

        XCTAssertEqual(packets.count, 3)

        let head = bytes(packets[0])
        XCTAssertEqual(head.count, 20)
        XCTAssertEqual(head[0], 0)
        XCTAssertEqual(head[1], 1)
        XCTAssertEqual(head[2], 2)
        XCTAssertEqual(head[3], 7)
        XCTAssertEqual(head[4], RingCmdType.send.rawValue)
        XCTAssertEqual(head[5], RingDataType.startupBundle)
        XCTAssertEqual(head[6], 0)
        XCTAssertEqual(head[7], 0)
        XCTAssertEqual(Int(head[8]) | (Int(head[9]) << 8), 30)
        XCTAssertEqual(Array(head[10..<20]), Array(payload[0..<10]))

        let page1 = bytes(packets[1])
        XCTAssertEqual(page1[0], 1)
        XCTAssertEqual(Array(page1[1..<20]), Array(payload[10..<29]))

        let page2 = bytes(packets[2])
        XCTAssertEqual(page2[0], 2)
        XCTAssertEqual(page2[1], payload[29])
        XCTAssertEqual(Array(page2[2..<20]), [UInt8](repeating: 0, count: 18))
    }

    func testPacketizerHandlesEmptyAndSmallPayloads() {
        let packetizer = RingPacketizer()
        let empty = packetizer.packets(for: RingFrame(cmdType: .request, dataType: 5, payload: [], seq: 3))
        XCTAssertEqual(empty.count, 1)
        let emptyHead = bytes(empty[0])
        XCTAssertEqual(emptyHead[2], 0)
        XCTAssertEqual(emptyHead[8], 0)
        XCTAssertEqual(emptyHead[9], 0)

        let ten = packetizer.packets(for: RingFrame(cmdType: .send, dataType: 128, payload: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]))
        XCTAssertEqual(ten.count, 1)
        XCTAssertEqual(bytes(ten[0])[2], 0)

        let eleven = packetizer.packets(for: RingFrame(cmdType: .send, dataType: 128, payload: [UInt8](repeating: 1, count: 11)))
        XCTAssertEqual(eleven.count, 2)
        XCTAssertEqual(bytes(eleven[0])[2], 1)
    }

    func testAssemblerRebuildsFrameAndTrimsPadding() {
        var encoder = RingEncoder()
        let bundle = encoder.startupBundle(profile: RingProfile(), goalSteps: 8000, firstPair: false)
        let packets = RingPacketizer().packets(for: bundle)
        XCTAssertGreaterThan(packets.count, 1)

        let assembler = RingFrameAssembler()
        for packet in packets.dropLast() {
            XCTAssertNil(assembler.append(packet))
        }
        let rebuilt = assembler.append(packets[packets.count - 1])

        XCTAssertEqual(rebuilt?.cmdType, .send)
        XCTAssertEqual(rebuilt?.dataType, RingDataType.startupBundle)
        XCTAssertEqual(rebuilt?.seq, bundle.seq)
        XCTAssertEqual(rebuilt?.devType, bundle.devType)
        XCTAssertEqual(rebuilt?.payload, bundle.payload)

        // A padded last page must be cut back to the declared payload length.
        let padded = RingFrame(cmdType: .sendNoAck, dataType: 5, payload: (0..<30).map { UInt8($0) }, seq: 4)
        let paddedPackets = RingPacketizer().packets(for: padded)
        let paddedAssembler = RingFrameAssembler()
        XCTAssertNil(paddedAssembler.append(paddedPackets[0]))
        XCTAssertNil(paddedAssembler.append(paddedPackets[1]))
        XCTAssertEqual(paddedAssembler.append(paddedPackets[2])?.payload, padded.payload)
    }

    func testAssemblerDropsOutOfOrderContinuation() {
        let payload = (0..<30).map { UInt8($0) }
        let packets = RingPacketizer().packets(for: RingFrame(cmdType: .sendNoAck, dataType: 5, payload: payload, seq: 9))
        let assembler = RingFrameAssembler()

        XCTAssertNil(assembler.append(packets[0]))
        XCTAssertNil(assembler.append(packets[2]))
        XCTAssertNil(assembler.append(packets[1]))
    }

    func testAssemblerReadsDeviceAck() {
        var packet = [UInt8](repeating: 0, count: 20)
        packet[0] = 0
        packet[1] = 1
        packet[3] = 12
        packet[4] = RingCmdType.ack.rawValue
        packet[5] = RingDataType.battery
        packet[8] = 1
        packet[10] = 1

        let frame = RingFrameAssembler().append(Data(packet))
        XCTAssertEqual(frame?.cmdType, .ack)
        XCTAssertEqual(frame?.dataType, RingDataType.battery)
        XCTAssertEqual(frame?.seq, 12)
        XCTAssertEqual(frame?.payload, [1])
    }

    // MARK: - Encoder

    func testEncoderBytesMatchWireLayout() {
        let male = RingEncoder.userInfoBytes(RingProfile(age: 34, heightCm: 175, weightKg: 72, isMale: true))
        XCTAssertEqual(male, [0, 0, 0, 0, 0, 34, 175, 72, 0])

        let female = RingEncoder.userInfoBytes(RingProfile(age: 29, heightCm: 165, weightKg: 58, isMale: false))
        XCTAssertEqual(female[4], 1)

        let clamped = RingEncoder.userInfoBytes(RingProfile(age: 5, heightCm: 50, weightKg: 500, isMale: true))
        XCTAssertEqual(clamped[5], 5)
        XCTAssertEqual(clamped[6], 100)
        XCTAssertEqual(clamped[7], 250)

        let time = RingEncoder.timeBytes(date: Date(timeIntervalSince1970: 1_800_000_000), timeZone: TimeZone(secondsFromGMT: 3600)!)
        XCTAssertEqual(Array(time.prefix(4)), le32(1_800_000_000))
        XCTAssertEqual(Array(time.dropFirst(4).prefix(4)), le32(3600))
        XCTAssertEqual(time.count, 9)
        XCTAssertEqual(time[8], 0)

        let goal = RingEncoder.goalBytes(steps: 8000)
        XCTAssertEqual(goal, [0x40, 0x1F, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
        let clampedGoal = RingEncoder.goalBytes(steps: 999_999)
        XCTAssertEqual(Array(clampedGoal.prefix(4)), [0x40, 0x0D, 0x03, 0x00])
    }

    func testStartupBundleContainsAllPropertiesAndPairFlag() {
        var encoder = RingEncoder()
        let first = encoder.startupBundle(
            profile: RingProfile(age: 30, heightCm: 170, weightKg: 70, isMale: true),
            goalSteps: 8000,
            firstPair: true
        )

        XCTAssertEqual(first.cmdType, .send)
        XCTAssertEqual(first.dataType, RingDataType.startupBundle)
        let properties = tlvProperties(first.payload)
        XCTAssertEqual(properties.map { $0.type }, [102, 104, 124, 103, 109, 111, 120])
        XCTAssertEqual(properties[0].data.count, 9)
        XCTAssertEqual(properties[1].data.count, 9)
        XCTAssertEqual(properties[2].data, [1, 0xFF, 0xFF, 0, 0])
        XCTAssertEqual(properties[3].data, [0])
        XCTAssertEqual(properties[4].data, [1])
        XCTAssertEqual(properties[5].data.count, 16)
        XCTAssertEqual(properties[6].data, [1, 0])

        let declaredTotal = Int(first.payload[0]) | (Int(first.payload[1]) << 8)
        XCTAssertEqual(declaredTotal, first.payload.count - 2)

        let later = encoder.startupBundle(profile: RingProfile(), goalSteps: 8000, firstPair: false)
        XCTAssertEqual(tlvProperties(later.payload)[6].data, [0, 0])
    }

    func testAutoMonitoringAndLiveToggles() {
        var encoder = RingEncoder()
        let monitoring = encoder.autoMonitoring(hrEnabled: true, intervalMinutes: 30, spo2Enabled: false)
        XCTAssertEqual(monitoring.cmdType, .send)
        XCTAssertEqual(monitoring.dataType, RingDataType.autoMonitoring)
        XCTAssertEqual(monitoring.payload, [1, 0, 30, 0, 0, 0, 0, 0])

        // The live heart-rate toggle is opcode 24. Opcode 7 is the incoming stream from the ring.
        let on = encoder.realHeartRate(on: true)
        XCTAssertEqual(on.cmdType, .send)
        XCTAssertEqual(on.dataType, 24)
        XCTAssertEqual(on.payload, [1])
        let off = encoder.realHeartRate(on: false)
        XCTAssertEqual(off.dataType, 24)
        XCTAssertEqual(off.payload, [0])
        XCTAssertNotEqual(on.seq, off.seq)

        let find = encoder.findDevice()
        XCTAssertEqual(find.dataType, RingDataType.findDevice)
        XCTAssertEqual(find.payload, [1])

        let unbind = encoder.unbind()
        XCTAssertEqual(unbind.dataType, RingDataType.unbind)
        XCTAssertEqual(unbind.payload, [1])

        let request = encoder.request(RingDataType.historySteps)
        XCTAssertEqual(request.cmdType, .request)
        XCTAssertEqual(request.dataType, RingDataType.historySteps)
        XCTAssertEqual(request.payload, [])
    }

    // MARK: - Decoder

    func testDecoderBatteryAndFirmware() {
        let decoder = RingDecoder()

        let batteryEvents = decoder.decode(RingFrame(cmdType: .send, dataType: RingDataType.battery, payload: [87]))
        XCTAssertEqual(batteryEvents.count, 1)
        if case .battery(let percent) = batteryEvents[0] {
            XCTAssertEqual(percent, 87)
        } else {
            XCTFail("Expected a battery event.")
        }

        let infoEvents = decoder.decode(RingFrame(cmdType: .send, dataType: RingDataType.deviceInfo, payload: [1, 2, 3, 4, 5, 6]))
        XCTAssertEqual(infoEvents.count, 1)
        if case .firmware(let version) = infoEvents[0] {
            XCTAssertEqual(version, "2.3.4.5.6")
        } else {
            XCTFail("Expected a firmware event.")
        }
    }

    func testDecoderStepsAndHeartHistory() {
        let decoder = RingDecoder()
        let timestamp: UInt32 = 1_800_000_000

        let sport = record(length: 20, parts: [
            (0, le32(timestamp)),
            (4, le32(1234)),
            (8, [0x10, 0x27, 0x00]),
        ])
        let stepEvents = decoder.decode(RingFrame(cmdType: .sendNoAck, dataType: RingDataType.historySteps, payload: envelope([sport])))
        XCTAssertEqual(stepEvents.count, 1)
        if case .steps(let start, let steps, let distance) = stepEvents[0] {
            XCTAssertEqual(Int(start.timeIntervalSince1970), Int(timestamp))
            XCTAssertEqual(steps, 1234)
            XCTAssertEqual(distance, 10_000, accuracy: 0.001)
        } else {
            XCTFail("Expected a steps event.")
        }

        let heart = le32(timestamp) + [62]
        let heartEvents = decoder.decode(RingFrame(cmdType: .sendNoAck, dataType: RingDataType.historyHeartRate, payload: envelope([heart])))
        XCTAssertEqual(heartEvents.count, 1)
        if case .heartRate(let bpm, let time) = heartEvents[0] {
            XCTAssertEqual(bpm, 62)
            XCTAssertEqual(Int(time.timeIntervalSince1970), Int(timestamp))
        } else {
            XCTFail("Expected a heart-rate event.")
        }
    }

    func testDecoderVitals() {
        let decoder = RingDecoder()
        let timestamp: UInt32 = 1_800_000_000
        let base = le32(timestamp)

        let spo2Events = decoder.decode(RingFrame(cmdType: .sendNoAck, dataType: RingDataType.historySpO2, payload: envelope([base + [97]])))
        if case .spo2(let value, _) = spo2Events[0] {
            XCTAssertEqual(value, 97, accuracy: 0.001)
        } else {
            XCTFail("Expected an SpO2 event.")
        }

        let hrvEvents = decoder.decode(RingFrame(cmdType: .sendNoAck, dataType: RingDataType.historyHRV, payload: envelope([base + [48]])))
        if case .hrv(let value, _) = hrvEvents[0] {
            XCTAssertEqual(value, 48, accuracy: 0.001)
        } else {
            XCTFail("Expected an HRV event.")
        }

        let stressEvents = decoder.decode(RingFrame(cmdType: .sendNoAck, dataType: RingDataType.historyStress, payload: envelope([base + [31]])))
        if case .stress(let value, _) = stressEvents[0] {
            XCTAssertEqual(value, 31)
        } else {
            XCTFail("Expected a stress event.")
        }

        let temperature = base + [0x6D, 0x01] // 365 -> 36.5 C
        let tempEvents = decoder.decode(RingFrame(cmdType: .sendNoAck, dataType: RingDataType.historyTemperature, payload: envelope([temperature])))
        if case .temperature(let celsius, _) = tempEvents[0] {
            XCTAssertEqual(celsius, 36.5, accuracy: 0.001)
        } else {
            XCTFail("Expected a temperature event.")
        }
    }

    func testDecoderBuildsSleepTimelineFromPages() {
        let t0: UInt32 = 1_800_000_000
        let entries: [[UInt8]] = [
            [1] + le32(t0),
            [3] + le32(t0),
            [2] + le32(t0 + 3600),
            [4] + le32(t0 + 7200),
        ]
        var payload: [UInt8] = [0, 0, 1, UInt8(entries.count)]
        for entry in entries { payload.append(contentsOf: entry) }
        for _ in entries.count..<15 { payload.append(contentsOf: [0, 0, 0, 0, 0]) }
        let total = payload.count - 2
        payload[0] = UInt8(total & 0xFF)
        payload[1] = UInt8((total >> 8) & 0xFF)

        let events = RingDecoder().decode(RingFrame(cmdType: .sendNoAck, dataType: RingDataType.sleep, payload: payload))
        XCTAssertEqual(events.count, 1)
        if case .sleep(let start, let stages) = events[0] {
            XCTAssertEqual(Int(start.timeIntervalSince1970), Int(t0))
            XCTAssertEqual(stages.count, 120)
            XCTAssertEqual(stages.filter { $0 == .light }.count, 60)
            XCTAssertEqual(stages.filter { $0 == .deep }.count, 60)
        } else {
            XCTFail("Expected a sleep event.")
        }
    }
}
