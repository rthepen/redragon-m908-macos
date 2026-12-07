import Foundation

/// Constants and memory addresses for the Redragon Impact M908 (04d9:fc4d) onboard memory.
public enum M908MemoryMap {
    public static let vendorID: Int = 0x04D9
    public static let productID: Int = 0xFC4D
    public static let configUsagePage: Int = 0xFFA0
    public static let configUsage: Int = 0x0001

    public static let profileCount = 5
    public static let dpiStageCount = 5
    public static let buttonCount = 20
    public static let macroCount = 15
    public static let macroSlotBytes = 200
    public static let maxMacroEvents = 63

    /// Base memory addresses for profiles 0..4.
    public static let profileBases: [UInt16] = [0x0040, 0x0100, 0x01B0, 0x0260, 0x0310]

    /// Global configuration addresses.
    public static let activeProfileAddress: UInt16 = 0x002C // 2 bytes: [profileIndex, 0x00]
    public static let scrollLinesBaseAddress: UInt16 = 0x0020 // + 2 * p
    public static let pollingRateBaseAddress: UInt16 = 0x0032 // + 2 * p (1 byte + 0x00)
    public static let globalHeaderAddress: UInt16 = 0x003E // 2 bytes: 00 00
    public static let ledGroupHeaderAddress: UInt16 = 0x0446 // 2 bytes: 00 00
    public static let ledBaseAddress: UInt16 = 0x0449 // + 8 * p (6 bytes: R, G, B, mode, speed, sub)
    public static let ledBrightnessOffset: UInt16 = 0x0006 // 0x044F + 8 * p (1 byte: 1..3)
    public static let macroBaseAddress: UInt16 = 0x0478 // + 200 * m

    /// Per-profile relative offsets from `profileBases[p]`.
    public static let activeDPISubOffset: UInt16 = 0x0002 // 1 byte: 0..4
    public static let dpiStagesOffset: UInt16 = 0x0004 // + 6 * i (5 bytes: enabled, xCode, xFlag, yCode, yFlag)
    public static let buttonsOffset: UInt16 = 0x0042 // + 4 * slotIndex

    /// Maps logical button slot (0..19) to hardware slot index.
    /// Slots 0..17 map directly; slots 18 & 19 (scroll up/down) map to 0x16 & 0x17.
    public static func hardwareButtonSlot(for logicalSlot: Int) -> Int {
        switch logicalSlot {
        case 18: return 0x16
        case 19: return 0x17
        default: return logicalSlot
        }
    }

    public static func buttonAddress(profile: Int, logicalSlot: Int) -> UInt16 {
        let hwSlot = hardwareButtonSlot(for: logicalSlot)
        return profileBases[profile] + buttonsOffset + UInt16(hwSlot * 4)
    }

    public static func dpiStageAddress(profile: Int, stage: Int) -> UInt16 {
        profileBases[profile] + dpiStagesOffset + UInt16(stage * 6)
    }

    public static func activeDPIAddress(profile: Int) -> UInt16 {
        profileBases[profile] + activeDPISubOffset
    }

    public static func pollingRateAddress(profile: Int) -> UInt16 {
        pollingRateBaseAddress + UInt16(profile * 2)
    }

    public static func scrollLinesAddress(profile: Int) -> UInt16 {
        scrollLinesBaseAddress + UInt16(profile * 2)
    }

    public static func ledAddress(profile: Int) -> UInt16 {
        ledBaseAddress + UInt16(profile * 8)
    }

    public static func ledBrightnessAddress(profile: Int) -> UInt16 {
        ledAddress(profile: profile) + ledBrightnessOffset
    }

    public static func macroAddress(index: Int) -> UInt16 {
        macroBaseAddress + UInt16(index * macroSlotBytes)
    }

    /// HID Feature Report IDs and sizes (including byte 0 report ID).
    public enum Report {
        public static let smallID: UInt8 = 0x02
        public static let smallSize = 16 // 1 ID + 7 header + 8 payload max

        public static let mediumID: UInt8 = 0x03
        public static let mediumSize = 64 // 1 ID + 7 header + 56 payload max

        public static let macroID: UInt8 = 0x04
        public static let macroSize = 256 // 1 ID + 7 header + 248 payload max
    }

    /// Protocol command opcodes (byte 1).
    public enum Command {
        public static let apply: UInt8 = 0xF1
        public static let read: UInt8 = 0xF2
        public static let write: UInt8 = 0xF3
        public static let session: UInt8 = 0xF5
    }

    /// Apply bitmasks for command `F1 02 <mask>`.
    public enum ApplyMask {
        public static let profile: UInt8 = 0x01
        public static let dpi: UInt8 = 0x02
        public static let buttons: UInt8 = 0x04
        public static let polling: UInt8 = 0x08
        public static let dpiLevel: UInt8 = 0x10
    }
}

/// Polling rate options supported by the M908.
public enum PollingRate: Int, Codable, CaseIterable, Sendable, Comparable {
    case hz125 = 125
    case hz250 = 250
    case hz500 = 500
    case hz1000 = 1000

    public var firmwareByte: UInt8 {
        switch self {
        case .hz125: return 0x08
        case .hz250: return 0x04
        case .hz500: return 0x02
        case .hz1000: return 0x01
        }
    }

    public init?(firmwareByte: UInt8) {
        switch firmwareByte {
        case 0x08: self = .hz125
        case 0x04: self = .hz250
        case 0x02: self = .hz500
        case 0x01: self = .hz1000
        default: return nil
        }
    }

    public static func < (lhs: PollingRate, rhs: PollingRate) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}
