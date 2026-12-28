import Foundation
import CoreBluetooth

// The Bluetooth protocol code in this file and in RingCodec.swift is adapted from
// PulseLoopiOS (https://github.com/saksham2001/PulseLoopiOS), licensed under CC BY 4.0.
// Changes: trimmed to the LuckRing ring family, renamed types, and added range checks.
// PulseLoop's notes say the protocol was rebuilt from the LuckRing vendor SDK ("K6").
// This is an unofficial protocol and is not supported by Halo or Coolwear.

enum RingUUID {
    /// Primary service for rings that pair with the LuckRing app.
    static let service = CBUUID(string: "0000F618-0000-1000-8000-00805F9B34FB")
    /// The ring sends every reply and data frame here.
    static let notify = CBUUID(string: "0000B001-0000-1000-8000-00805F9B34FB")
    /// The app writes 20-byte packets here (write without response).
    static let write = CBUUID(string: "0000B002-0000-1000-8000-00805F9B34FB")
    /// Manufacturer company ID 0xFF64 in little-endian order.
    static let manufacturerPrefix: [UInt8] = [0x64, 0xFF]
    /// Default device type byte. The ring echoes it back in its ACK.
    static let defaultDeviceType: UInt8 = 1
}

enum RingCmdType: UInt8 {
    case send = 1
    case sendNoAck = 2
    case request = 3
    case ack = 4
}

enum RingDataType {
    static let deviceInfo: UInt8 = 2
    static let battery: UInt8 = 3
    static let realSteps: UInt8 = 4
    static let historySteps: UInt8 = 5
    static let sleep: UInt8 = 6
    static let realHeartRate: UInt8 = 7
    /// App-to-ring toggle that starts or stops the live heart-rate stream (the ring answers on `realHeartRate`).
    static let realHeartRateToggle: UInt8 = 24
    static let historyHeartRate: UInt8 = 8
    static let settingsSync: UInt8 = 9
    static let findDevice: UInt8 = 11
    static let functionControl: UInt8 = 22
    static let historySpO2: UInt8 = 40
    static let historyBloodPressure: UInt8 = 41
    static let historyHRV: UInt8 = 42
    static let realHRV: UInt8 = 45
    static let realTemperature: UInt8 = 46
    static let historyTemperature: UInt8 = 47
    static let realStress: UInt8 = 52
    static let historyStress: UInt8 = 53
    static let userInfo: UInt8 = 102
    static let language: UInt8 = 103
    static let time: UInt8 = 104
    static let dataSwitch: UInt8 = 109
    static let startupBundle: UInt8 = 110
    static let goals: UInt8 = 111
    static let reset: UInt8 = 118
    static let pairFinish: UInt8 = 120
    static let callAlarm: UInt8 = 124
    static let autoMonitoring: UInt8 = 128
    static let noAckData: UInt8 = 144
    static let unbind: UInt8 = 159
}

enum RingBytes {
    static func u16(_ bytes: [UInt8], _ index: Int) -> Int {
        guard bytes.count >= index + 2 else { return 0 }
        return Int(bytes[index]) | (Int(bytes[index + 1]) << 8)
    }

    static func u24(_ bytes: [UInt8], _ index: Int) -> Int {
        guard bytes.count >= index + 3 else { return 0 }
        return Int(bytes[index]) | (Int(bytes[index + 1]) << 8) | (Int(bytes[index + 2]) << 16)
    }

    static func u32(_ bytes: [UInt8], _ index: Int) -> UInt32 {
        guard bytes.count >= index + 4 else { return 0 }
        return UInt32(bytes[index]) |
            (UInt32(bytes[index + 1]) << 8) |
            (UInt32(bytes[index + 2]) << 16) |
            (UInt32(bytes[index + 3]) << 24)
    }

    static func le16(_ value: Int) -> [UInt8] {
        [UInt8(value & 0xFF), UInt8((value >> 8) & 0xFF)]
    }

    static func le32(_ value: UInt32) -> [UInt8] {
        [
            UInt8(value & 0xFF),
            UInt8((value >> 8) & 0xFF),
            UInt8((value >> 16) & 0xFF),
            UInt8((value >> 24) & 0xFF),
        ]
    }
}

struct RingFrame {
    var cmdType: RingCmdType
    var dataType: UInt8
    var payload: [UInt8]
    var seq: UInt8 = 0
    var devType: UInt8 = RingUUID.defaultDeviceType
}

struct RingPacketizer {
    static let packetSize = 20
    private static let headPayload = 10
    private static let continuationPayload = 19

    static func continuationPages(payloadLength: Int) -> Int {
        guard payloadLength > headPayload else { return 0 }
        let remainder = payloadLength - headPayload
        return remainder / continuationPayload + (remainder % continuationPayload > 0 ? 1 : 0)
    }

    func packets(for frame: RingFrame) -> [Data] {
        let payload = frame.payload
        let pages = Self.continuationPages(payloadLength: payload.count)

        var head = [UInt8](repeating: 0, count: Self.packetSize)
        head[0] = 0
        head[1] = frame.devType
        head[2] = UInt8(min(pages, 255))
        head[3] = frame.seq
        head[4] = frame.cmdType.rawValue
        head[5] = frame.dataType
        head[6] = 0
        head[7] = 0
        head[8] = UInt8(payload.count & 0xFF)
        head[9] = UInt8((payload.count >> 8) & 0xFF)
        for index in 0..<min(Self.headPayload, payload.count) {
            head[Self.headPayload + index] = payload[index]
        }
        var output = [Data(head)]

        if pages > 0 {
            for page in 1...pages {
                var packet = [UInt8](repeating: 0, count: Self.packetSize)
                packet[0] = UInt8(min(page, 255))
                let start = Self.headPayload + (page - 1) * Self.continuationPayload
                for offset in 0..<Self.continuationPayload where start + offset < payload.count {
                    packet[1 + offset] = payload[start + offset]
                }
                output.append(Data(packet))
            }
        }
        return output
    }

    /// The ring re-sends a frame until the app acknowledges it. Echo the frame's seq and devType.
    func ack(dataType: UInt8, seq: UInt8, devType: UInt8) -> Data {
        var packet = [UInt8](repeating: 0, count: Self.packetSize)
        packet[1] = devType
        packet[3] = seq
        packet[4] = RingCmdType.ack.rawValue
        packet[5] = dataType
        packet[8] = 1
        packet[10] = 1
        return Data(packet)
    }
}

/// Rebuilds whole frames from fixed 20-byte notification packets.
final class RingFrameAssembler {
    private struct Partial {
        let cmdType: RingCmdType
        let dataType: UInt8
        let seq: UInt8
        let devType: UInt8
        let totalPages: Int
        let declaredLength: Int
        var payload: [UInt8]
        var receivedPages: Int
    }

    private var partial: Partial?

    func reset() {
        partial = nil
    }

    func append(_ data: Data) -> RingFrame? {
        let bytes = [UInt8](data)
        guard bytes.count >= RingPacketizer.packetSize else { return nil }
        if bytes[0] == 0 {
            return handleHead(bytes)
        }
        return handleContinuation(bytes)
    }

    private func handleHead(_ bytes: [UInt8]) -> RingFrame? {
        let devType = bytes[1]
        let seq = bytes[3]
        let rawCmd = bytes[4] & 0x0F
        let dataType = bytes[5]
        let cmdType = RingCmdType(rawValue: rawCmd) ?? .send

        if cmdType == .ack {
            partial = nil
            return RingFrame(cmdType: .ack, dataType: dataType, payload: [bytes[10]], seq: seq, devType: devType)
        }

        let declaredLength = RingBytes.u16(bytes, 8)
        let totalPages = Int(bytes[2])
        let firstChunk = Array(bytes[10..<min(20, 10 + max(0, declaredLength))])

        if totalPages == 0 {
            partial = nil
            return RingFrame(
                cmdType: cmdType,
                dataType: dataType,
                payload: Array(firstChunk.prefix(declaredLength)),
                seq: seq,
                devType: devType
            )
        }

        partial = Partial(
            cmdType: cmdType,
            dataType: dataType,
            seq: seq,
            devType: devType,
            totalPages: totalPages,
            declaredLength: declaredLength,
            payload: firstChunk,
            receivedPages: 0
        )
        return nil
    }

    private func handleContinuation(_ bytes: [UInt8]) -> RingFrame? {
        guard var current = partial else { return nil }
        let pageIndex = Int(bytes[0])
        guard pageIndex == current.receivedPages + 1 else {
            partial = nil
            return nil
        }
        current.payload.append(contentsOf: bytes[1..<20])
        current.receivedPages = pageIndex
        partial = current

        guard current.receivedPages >= current.totalPages else { return nil }
        partial = nil
        return RingFrame(
            cmdType: current.cmdType,
            dataType: current.dataType,
            payload: Array(current.payload.prefix(current.declaredLength)),
            seq: current.seq,
            devType: current.devType
        )
    }
}

/// TLV container used by the startup bundle and settings reply.
enum RingTLV {
    struct Property {
        let type: UInt8
        let data: [UInt8]
    }

    static func encode(_ properties: [Property]) -> [UInt8] {
        var body: [UInt8] = []
        for property in properties {
            body.append(contentsOf: RingBytes.le16(property.data.count + 3))
            body.append(property.type)
            body.append(contentsOf: property.data)
        }
        var output = RingBytes.le16(body.count + 1)
        output.append(UInt8(properties.count & 0xFF))
        output.append(contentsOf: body)
        return output
    }
}
