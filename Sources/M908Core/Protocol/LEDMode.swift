import Foundation

/// M908 Family-3 RGB LED modes.
public enum LEDMode: String, Codable, CaseIterable, Sendable {
    case off
    case steady
    case breathing
    case rainbow
    case wave
    case alternating
    case reactive
    case flash

    public var displayName: String {
        switch self {
        case .off: return "Off"
        case .steady: return "Steady"
        case .breathing: return "Breathing"
        case .rainbow: return "Rainbow"
        case .wave: return "Wave"
        case .alternating: return "Alternating"
        case .reactive: return "Reactive"
        case .flash: return "Flash"
        }
    }

    public var supportsColor: Bool {
        switch self {
        case .steady, .breathing, .reactive, .flash: return true
        case .off, .rainbow, .wave, .alternating: return false
        }
    }

    public var supportsSpeed: Bool {
        switch self {
        case .off, .steady: return false
        case .breathing, .rainbow, .wave, .alternating, .reactive, .flash: return true
        }
    }

    /// Encodes mode, speed (UI 1..8 -> firmware 9 - speed), and sub-mode byte.
    public func encode(speed: Int) -> (mode: UInt8, speed: UInt8, sub: UInt8) {
        let clampedSpeed = max(1, min(8, speed))
        let fwSpeed = UInt8(9 - clampedSpeed)
        switch self {
        case .off: return (0x00, 0x00, 0x00)
        case .steady: return (0x01, 0x00, 0x02)
        case .breathing: return (0x01, fwSpeed, 0x04)
        case .rainbow: return (0x01, fwSpeed, 0x08)
        case .wave: return (0x02, fwSpeed, 0x00)
        case .alternating: return (0x06, fwSpeed, 0x00)
        case .reactive: return (0x07, fwSpeed, 0x00)
        case .flash: return (0x01, fwSpeed, 0x10)
        }
    }

    public static func decode(mode: UInt8, speedByte: UInt8, sub: UInt8) -> (mode: LEDMode, speed: Int) {
        let uiSpeed = max(1, min(8, 9 - Int(speedByte)))
        switch (mode, sub) {
        case (0x00, _): return (.off, 4)
        case (0x01, 0x02): return (.steady, 4)
        case (0x01, 0x04): return (.breathing, uiSpeed)
        case (0x01, 0x08): return (.rainbow, uiSpeed)
        case (0x01, 0x10): return (.flash, uiSpeed)
        case (0x02, _): return (.wave, uiSpeed)
        case (0x06, _): return (.alternating, uiSpeed)
        case (0x07, _): return (.reactive, uiSpeed)
        default:
            // Fallback for unofficial modes (e.g., breathing_rainbow 1/1, button_reactive 3/0, random 4/0)
            return (.rainbow, uiSpeed)
        }
    }
}

public struct RGBColor: Codable, Equatable, Sendable {
    public var r: UInt8
    public var g: UInt8
    public var b: UInt8

    public init(r: UInt8, g: UInt8, b: UInt8) {
        self.r = r
        self.g = g
        self.b = b
    }

    public init?(hex: String) {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") { cleaned.removeFirst() }
        guard cleaned.count == 6, let val = UInt32(cleaned, radix: 16) else { return nil }
        self.r = UInt8((val >> 16) & 0xFF)
        self.g = UInt8((val >> 8) & 0xFF)
        self.b = UInt8(val & 0xFF)
    }

    public var hexString: String {
        String(format: "#%02X%02X%02X", r, g, b)
    }
}

public struct LEDSettings: Codable, Equatable, Sendable {
    public var mode: LEDMode
    public var color: RGBColor
    public var brightness: Int // 1..3
    public var speed: Int // 1..8

    public init(mode: LEDMode = .rainbow, color: RGBColor = RGBColor(r: 255, g: 0, b: 0), brightness: Int = 2, speed: Int = 4) {
        self.mode = mode
        self.color = color
        self.brightness = max(1, min(3, brightness))
        self.speed = max(1, min(8, speed))
    }
}
