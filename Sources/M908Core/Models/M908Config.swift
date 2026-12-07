import Foundation

public struct DPIStage: Equatable, Sendable, Identifiable {
    public let index: Int // 0..4
    public var enabled: Bool
    public var xDPI: Int
    public var yDPI: Int

    public var id: Int { index }

    public init(index: Int, enabled: Bool = true, xDPI: Int = 1000, yDPI: Int = 1000) {
        self.index = index
        self.enabled = enabled
        self.xDPI = xDPI
        self.yDPI = yDPI
    }

    public var isLinked: Bool { xDPI == yDPI }
}

public struct M908Profile: Equatable, Sendable, Identifiable {
    public let index: Int // 0..4 (UI 1..5)
    public var activeDPIStage: Int // 0..4
    public var dpiStages: [DPIStage] // 5 stages
    public var pollingRate: PollingRate
    public var scrollLines: UInt8
    public var led: LEDSettings
    public var buttons: [ButtonAction] // 20 slots (ButtonSlot 0..19)

    public var id: Int { index }

    public init(
        index: Int,
        activeDPIStage: Int = 0,
        dpiStages: [DPIStage] = [
            DPIStage(index: 0, enabled: true, xDPI: 500, yDPI: 500),
            DPIStage(index: 1, enabled: true, xDPI: 1000, yDPI: 1000),
            DPIStage(index: 2, enabled: true, xDPI: 2000, yDPI: 2000),
            DPIStage(index: 3, enabled: true, xDPI: 3000, yDPI: 3000),
            DPIStage(index: 4, enabled: true, xDPI: 6200, yDPI: 6200),
        ],
        pollingRate: PollingRate = .hz500,
        scrollLines: UInt8 = 1,
        led: LEDSettings = LEDSettings(),
        buttons: [ButtonAction] = M908Profile.defaultButtons()
    ) {
        self.index = index
        self.activeDPIStage = activeDPIStage
        self.dpiStages = dpiStages
        self.pollingRate = pollingRate
        self.scrollLines = scrollLines
        self.led = led
        self.buttons = buttons
    }

    public static func defaultButtons() -> [ButtonAction] {
        [
            .leftClick,                             // 0: left
            .rightClick,                            // 1: right
            .middleClick,                           // 2: middle
            .rapidFire(target: .leftClick, repeats: 3, delayMs: 10), // 3: fire
            .special(.dpiUp),                       // 4: dpi_up
            .special(.dpiDown),                     // 5: dpi_down
            .key(0x1E),                             // 6: side_1 -> "1"
            .key(0x1F),                             // 7: side_2 -> "2"
            .key(0x20),                             // 8: side_3 -> "3"
            .key(0x21),                             // 9: side_4 -> "4"
            .key(0x22),                             // 10: side_5 -> "5"
            .key(0x23),                             // 11: side_6 -> "6"
            .key(0x24),                             // 12: side_7 -> "7"
            .key(0x25),                             // 13: side_8 -> "8"
            .key(0x26),                             // 14: side_9 -> "9"
            .key(0x27),                             // 15: side_10 -> "0"
            .key(0x2D),                             // 16: side_11 -> "-"
            .key(0x2E),                             // 17: side_12 -> "="
            .special(.scrollUp),                    // 18: scroll_up
            .special(.scrollDown),                  // 19: scroll_down
        ]
    }

    public func action(for slot: ButtonSlot) -> ButtonAction {
        guard slot.rawValue < buttons.count else { return .disabled }
        return buttons[slot.rawValue]
    }

    public mutating func setAction(_ action: ButtonAction, for slot: ButtonSlot) {
        guard slot.rawValue < buttons.count else { return }
        buttons[slot.rawValue] = action
    }

    public var hasLeftClick: Bool {
        buttons.contains(.leftClick)
    }
}

public struct M908Config: Equatable, Sendable {
    public var activeProfile: Int // 0..4
    public var profiles: [M908Profile] // 5 profiles
    public var macros: [M908Macro] // 15 macros

    public init(
        activeProfile: Int = 0,
        profiles: [M908Profile] = (0..<5).map { M908Profile(index: $0) },
        macros: [M908Macro] = (0..<15).map { M908Macro(index: $0) }
    ) {
        self.activeProfile = max(0, min(4, activeProfile))
        self.profiles = profiles
        self.macros = macros
    }
}

/// Raw memory snapshot used for factory backups and exact hardware restore.
public struct RawMemoryBackup: Codable, Equatable, Sendable {
    public let createdAt: Date
    public let deviceName: String
    public let vendorID: Int
    public let productID: Int
    /// Blocks keyed by hex address string (e.g. "0x0020") -> hex byte string.
    public let blocks: [String: String]

    public init(createdAt: Date = Date(), deviceName: String, vendorID: Int, productID: Int, blocks: [String: String]) {
        self.createdAt = createdAt
        self.deviceName = deviceName
        self.vendorID = vendorID
        self.productID = productID
        self.blocks = blocks
    }
}

public enum M908ValidationError: LocalizedError, Equatable, Sendable {
    case invalidJSON(String)
    case missingField(String)
    case invalidProfileIndex(Int)
    case invalidDPI(Int)
    case invalidPollingRate(Int)
    case invalidBrightness(Int)
    case invalidSpeed(Int)
    case invalidLEDMode(String)
    case invalidColorHex(String)
    case invalidButtonSlot(String)
    case invalidActionType(String)
    case invalidKeyName(String)
    case invalidModifier(String)
    case invalidMediaAction(String)
    case invalidMacroIndex(Int)
    case macroTooLong(index: Int, count: Int)
    case missingLeftClick(profileNumber: Int)

    public var errorDescription: String? {
        switch self {
        case .invalidJSON(let msg): return "Invalid JSON: \(msg)"
        case .missingField(let field): return "Missing required field: '\(field)'"
        case .invalidProfileIndex(let p): return "Profile index \(p) is out of range (expected 1..5)."
        case .invalidDPI(let d): return "DPI \(d) is not a valid PAW3327 step (100..6200 step 100, 6400..12400 step 200)."
        case .invalidPollingRate(let r): return "Polling rate \(r) Hz is invalid (expected 125, 250, 500, or 1000)."
        case .invalidBrightness(let b): return "LED brightness \(b) is invalid (expected 1..3)."
        case .invalidSpeed(let s): return "LED speed \(s) is invalid (expected 1..8)."
        case .invalidLEDMode(let m): return "Unknown LED mode '\(m)'."
        case .invalidColorHex(let c): return "Invalid hex color '\(c)' (expected #RRGGBB)."
        case .invalidButtonSlot(let s): return "Unknown button slot '\(s)'."
        case .invalidActionType(let t): return "Unknown button action type '\(t)'."
        case .invalidKeyName(let k): return "Unknown key name '\(k)'."
        case .invalidModifier(let m): return "Unknown modifier '\(m)' (expected cmd, ctrl, opt, shift)."
        case .invalidMediaAction(let m): return "Unknown media action '\(m)'."
        case .invalidMacroIndex(let i): return "Macro index \(i) is out of range (expected 1..15)."
        case .macroTooLong(let idx, let count): return "Macro \(idx) has \(count) events (max \(M908MemoryMap.maxMacroEvents))."
        case .missingLeftClick(let p): return "Safety guard: Profile \(p) has no 'left_click' binding. Assign 'left_click' to a button or explicitly override."
        }
    }
}
