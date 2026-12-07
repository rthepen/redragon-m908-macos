import Foundation

/// Exact PAW3327 (0xCFF) DPI <-> (code, flag) lookup table for Redragon Impact M908.
/// Supports 93 discrete steps: 100..6200 (step 100) and 6400..12400 (step 200).
public enum DPITable {
    public struct Entry: Sendable, Equatable {
        public let dpi: Int
        public let code: UInt8
        public let flag: UInt8
    }

    public static let entries: [Entry] = [
        Entry(dpi: 100, code: 0x02, flag: 0x00),
        Entry(dpi: 200, code: 0x04, flag: 0x00),
        Entry(dpi: 300, code: 0x06, flag: 0x00),
        Entry(dpi: 400, code: 0x09, flag: 0x00),
        Entry(dpi: 500, code: 0x0B, flag: 0x00),
        Entry(dpi: 600, code: 0x0D, flag: 0x00),
        Entry(dpi: 700, code: 0x0F, flag: 0x00),
        Entry(dpi: 800, code: 0x12, flag: 0x00),
        Entry(dpi: 900, code: 0x14, flag: 0x00),
        Entry(dpi: 1000, code: 0x16, flag: 0x00),
        Entry(dpi: 1100, code: 0x18, flag: 0x00),
        Entry(dpi: 1200, code: 0x1B, flag: 0x00),
        Entry(dpi: 1300, code: 0x1D, flag: 0x00),
        Entry(dpi: 1400, code: 0x1F, flag: 0x00),
        Entry(dpi: 1500, code: 0x21, flag: 0x00),
        Entry(dpi: 1600, code: 0x24, flag: 0x00),
        Entry(dpi: 1700, code: 0x26, flag: 0x00),
        Entry(dpi: 1800, code: 0x28, flag: 0x00),
        Entry(dpi: 1900, code: 0x2B, flag: 0x00),
        Entry(dpi: 2000, code: 0x2D, flag: 0x00),
        Entry(dpi: 2100, code: 0x2F, flag: 0x00),
        Entry(dpi: 2200, code: 0x31, flag: 0x00),
        Entry(dpi: 2300, code: 0x34, flag: 0x00),
        Entry(dpi: 2400, code: 0x36, flag: 0x00),
        Entry(dpi: 2500, code: 0x38, flag: 0x00),
        Entry(dpi: 2600, code: 0x3A, flag: 0x00),
        Entry(dpi: 2700, code: 0x3D, flag: 0x00),
        Entry(dpi: 2800, code: 0x3F, flag: 0x00),
        Entry(dpi: 2900, code: 0x41, flag: 0x00),
        Entry(dpi: 3000, code: 0x43, flag: 0x00),
        Entry(dpi: 3100, code: 0x46, flag: 0x00),
        Entry(dpi: 3200, code: 0x48, flag: 0x00),
        Entry(dpi: 3300, code: 0x4A, flag: 0x00),
        Entry(dpi: 3400, code: 0x4D, flag: 0x00),
        Entry(dpi: 3500, code: 0x4F, flag: 0x00),
        Entry(dpi: 3600, code: 0x51, flag: 0x00),
        Entry(dpi: 3700, code: 0x53, flag: 0x00),
        Entry(dpi: 3800, code: 0x56, flag: 0x00),
        Entry(dpi: 3900, code: 0x58, flag: 0x00),
        Entry(dpi: 4000, code: 0x5A, flag: 0x00),
        Entry(dpi: 4100, code: 0x5C, flag: 0x00),
        Entry(dpi: 4200, code: 0x5F, flag: 0x00),
        Entry(dpi: 4300, code: 0x61, flag: 0x00),
        Entry(dpi: 4400, code: 0x63, flag: 0x00),
        Entry(dpi: 4500, code: 0x66, flag: 0x00),
        Entry(dpi: 4600, code: 0x68, flag: 0x00),
        Entry(dpi: 4700, code: 0x6A, flag: 0x00),
        Entry(dpi: 4800, code: 0x6C, flag: 0x00),
        Entry(dpi: 4900, code: 0x6F, flag: 0x00),
        Entry(dpi: 5000, code: 0x71, flag: 0x00),
        Entry(dpi: 5100, code: 0x73, flag: 0x00),
        Entry(dpi: 5200, code: 0x75, flag: 0x00),
        Entry(dpi: 5300, code: 0x78, flag: 0x00),
        Entry(dpi: 5400, code: 0x7A, flag: 0x00),
        Entry(dpi: 5500, code: 0x7C, flag: 0x00),
        Entry(dpi: 5600, code: 0x7F, flag: 0x00),
        Entry(dpi: 5700, code: 0x81, flag: 0x00),
        Entry(dpi: 5800, code: 0x83, flag: 0x00),
        Entry(dpi: 5900, code: 0x85, flag: 0x00),
        Entry(dpi: 6000, code: 0x87, flag: 0x00),
        Entry(dpi: 6100, code: 0x8A, flag: 0x00),
        Entry(dpi: 6200, code: 0x8C, flag: 0x00),
        Entry(dpi: 6400, code: 0x48, flag: 0x01),
        Entry(dpi: 6600, code: 0x4A, flag: 0x01),
        Entry(dpi: 6800, code: 0x4D, flag: 0x01),
        Entry(dpi: 7000, code: 0x4F, flag: 0x01),
        Entry(dpi: 7200, code: 0x51, flag: 0x01),
        Entry(dpi: 7400, code: 0x53, flag: 0x01),
        Entry(dpi: 7600, code: 0x56, flag: 0x01),
        Entry(dpi: 7800, code: 0x58, flag: 0x01),
        Entry(dpi: 8000, code: 0x5A, flag: 0x01),
        Entry(dpi: 8200, code: 0x5C, flag: 0x01),
        Entry(dpi: 8400, code: 0x5F, flag: 0x01),
        Entry(dpi: 8600, code: 0x61, flag: 0x01),
        Entry(dpi: 8800, code: 0x63, flag: 0x01),
        Entry(dpi: 9000, code: 0x66, flag: 0x01),
        Entry(dpi: 9200, code: 0x68, flag: 0x01),
        Entry(dpi: 9400, code: 0x6A, flag: 0x01),
        Entry(dpi: 9600, code: 0x6C, flag: 0x01),
        Entry(dpi: 9800, code: 0x6F, flag: 0x01),
        Entry(dpi: 10000, code: 0x71, flag: 0x01),
        Entry(dpi: 10200, code: 0x73, flag: 0x01),
        Entry(dpi: 10400, code: 0x75, flag: 0x01),
        Entry(dpi: 10600, code: 0x78, flag: 0x01),
        Entry(dpi: 10800, code: 0x7A, flag: 0x01),
        Entry(dpi: 11000, code: 0x7C, flag: 0x01),
        Entry(dpi: 11200, code: 0x7F, flag: 0x01),
        Entry(dpi: 11400, code: 0x81, flag: 0x01),
        Entry(dpi: 11600, code: 0x83, flag: 0x01),
        Entry(dpi: 11800, code: 0x85, flag: 0x01),
        Entry(dpi: 12000, code: 0x87, flag: 0x01),
        Entry(dpi: 12200, code: 0x8A, flag: 0x01),
        Entry(dpi: 12400, code: 0x8C, flag: 0x01),
    ]

    public static let validValues: [Int] = entries.map(\.dpi)

    public static func isValid(_ dpi: Int) -> Bool {
        entries.contains { $0.dpi == dpi }
    }

    public static func encode(_ dpi: Int) -> (code: UInt8, flag: UInt8)? {
        guard let entry = entries.first(where: { $0.dpi == dpi }) else { return nil }
        return (entry.code, entry.flag)
    }

    public static func decode(code: UInt8, flag: UInt8) -> Int? {
        entries.first(where: { $0.code == code && $0.flag == flag })?.dpi
    }

    /// Snaps any arbitrary integer to the nearest valid M908 DPI step.
    public static func snap(_ dpi: Int) -> Int {
        entries.min(by: { abs($0.dpi - dpi) < abs($1.dpi - dpi) })?.dpi ?? 1000
    }
}
