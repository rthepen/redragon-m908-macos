import Foundation

/// Logical names for all 20 programmable inputs on the Redragon Impact M908.
public enum ButtonSlot: Int, Codable, CaseIterable, Sendable, Identifiable {
    case left = 0
    case right = 1
    case middle = 2
    case fire = 3
    case dpiUp = 4
    case dpiDown = 5
    case side1 = 6
    case side2 = 7
    case side3 = 8
    case side4 = 9
    case side5 = 10
    case side6 = 11
    case side7 = 12
    case side8 = 13
    case side9 = 14
    case side10 = 15
    case side11 = 16
    case side12 = 17
    case scrollUp = 18
    case scrollDown = 19

    public var id: Int { rawValue }

    public var jsonKey: String {
        switch self {
        case .left: return "left"
        case .right: return "right"
        case .middle: return "middle"
        case .fire: return "fire"
        case .dpiUp: return "dpi_up"
        case .dpiDown: return "dpi_down"
        case .side1: return "side_1"
        case .side2: return "side_2"
        case .side3: return "side_3"
        case .side4: return "side_4"
        case .side5: return "side_5"
        case .side6: return "side_6"
        case .side7: return "side_7"
        case .side8: return "side_8"
        case .side9: return "side_9"
        case .side10: return "side_10"
        case .side11: return "side_11"
        case .side12: return "side_12"
        case .scrollUp: return "scroll_up"
        case .scrollDown: return "scroll_down"
        }
    }

    public init?(jsonKey: String) {
        let normalized = jsonKey.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let match = Self.allCases.first(where: { $0.jsonKey == normalized }) else { return nil }
        self = match
    }

    public var displayName: String {
        switch self {
        case .left: return "Left Click"
        case .right: return "Right Click"
        case .middle: return "Middle Click"
        case .fire: return "Fire Button"
        case .dpiUp: return "DPI +"
        case .dpiDown: return "DPI -"
        case .side1: return "Side 1"
        case .side2: return "Side 2"
        case .side3: return "Side 3"
        case .side4: return "Side 4"
        case .side5: return "Side 5"
        case .side6: return "Side 6"
        case .side7: return "Side 7"
        case .side8: return "Side 8"
        case .side9: return "Side 9"
        case .side10: return "Side 10"
        case .side11: return "Side 11"
        case .side12: return "Side 12"
        case .scrollUp: return "Scroll Up"
        case .scrollDown: return "Scroll Down"
        }
    }

    public var isSideButton: Bool {
        rawValue >= 6 && rawValue <= 17
    }
}

public enum KeyboardLabelStyle: String, Codable, CaseIterable, Sendable {
    case windows
    case mac

    public var displayName: String {
        switch self {
        case .windows: return "Windows (⊞ / Alt / ⇧)"
        case .mac: return "Mac (⌘ / ⌥ / ⇧)"
        }
    }
}

/// Modifier flags for keyboard combo actions (`8F <mods> <key> 00`).
public struct KeyModifiers: OptionSet, Codable, Hashable, Sendable {
    public let rawValue: UInt8
    public init(rawValue: UInt8) { self.rawValue = rawValue }

    public static let ctrl  = KeyModifiers(rawValue: 0x01)
    public static let shift = KeyModifiers(rawValue: 0x02)
    public static let alt   = KeyModifiers(rawValue: 0x04) // Option on macOS
    public static let cmd   = KeyModifiers(rawValue: 0x08) // Command / Win / Super

    public var names: [String] {
        var result: [String] = []
        if contains(.cmd) { result.append("cmd") }
        if contains(.ctrl) { result.append("ctrl") }
        if contains(.alt) { result.append("opt") }
        if contains(.shift) { result.append("shift") }
        return result
    }

    public func displaySymbols(style: KeyboardLabelStyle) -> [String] {
        var result: [String] = []
        switch style {
        case .windows:
            if contains(.ctrl) { result.append("Ctrl") }
            if contains(.alt) { result.append("Alt") }
            if contains(.shift) { result.append("⇧") }
            if contains(.cmd) { result.append("⊞") }
        case .mac:
            if contains(.ctrl) { result.append("⌃") }
            if contains(.alt) { result.append("⌥") }
            if contains(.shift) { result.append("⇧") }
            if contains(.cmd) { result.append("⌘") }
        }
        return result
    }

    public static func from(names: [String]) throws -> KeyModifiers {
        var mods = KeyModifiers()
        for raw in names {
            switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "ctrl", "control": mods.insert(.ctrl)
            case "shift": mods.insert(.shift)
            case "alt", "opt", "option": mods.insert(.alt)
            case "cmd", "command", "win", "meta", "super", "gui": mods.insert(.cmd)
            default:
                throw M908ValidationError.invalidModifier(raw)
            }
        }
        return mods
    }
}

public enum RapidFireTarget: Equatable, Sendable {
    case leftClick
    case rightClick
    case middleClick
    case key(UInt8)

    public var firmwareByte: UInt8 {
        switch self {
        case .leftClick: return 0x81
        case .rightClick: return 0x82
        case .middleClick: return 0x84
        case .key(let code): return code
        }
    }

    public init(firmwareByte: UInt8) {
        switch firmwareByte {
        case 0x81: self = .leftClick
        case 0x82: self = .rightClick
        case 0x84: self = .middleClick
        default: self = .key(firmwareByte)
        }
    }

    public var jsonName: String {
        switch self {
        case .leftClick: return "left_click"
        case .rightClick: return "right_click"
        case .middleClick: return "middle_click"
        case .key(let code): return HIDKeycodes.name(for: code)
        }
    }
}

public enum SpecialMouseAction: String, Codable, CaseIterable, Sendable {
    case dpiCycle = "dpi_cycle"
    case dpiDown = "dpi_down"
    case dpiUp = "dpi_up"
    case scrollUp = "scroll_up"
    case scrollDown = "scroll_down"
    case profileSwitch = "profile_switch"
    case rateUp = "rate_up"
    case rateDown = "rate_down"
    case ledModeSwitch = "led_mode_switch"

    public var bytes: [UInt8] {
        switch self {
        case .dpiCycle: return [0x88, 0, 0, 0]
        case .dpiDown: return [0x89, 0, 0, 0]
        case .dpiUp: return [0x8A, 0, 0, 0]
        case .scrollUp: return [0x8B, 0, 0, 0]
        case .scrollDown: return [0x8C, 0, 0, 0]
        case .profileSwitch: return [0x8D, 0, 0, 0]
        case .rateUp: return [0x97, 0, 0, 0]
        case .rateDown: return [0x98, 0, 0, 0]
        case .ledModeSwitch: return [0x9B, 0x04, 0, 0]
        }
    }

    public var displayName: String {
        switch self {
        case .dpiCycle: return "DPI Cycle"
        case .dpiDown: return "DPI -"
        case .dpiUp: return "DPI +"
        case .scrollUp: return "Scroll Up"
        case .scrollDown: return "Scroll Down"
        case .profileSwitch: return "Profile Switch"
        case .rateUp: return "Polling Rate +"
        case .rateDown: return "Polling Rate -"
        case .ledModeSwitch: return "LED Mode Switch"
        }
    }
}

/// Decoded 4-byte M908 button action.
public enum ButtonAction: Equatable, Sendable {
    case leftClick
    case rightClick
    case middleClick
    case back
    case forward
    case special(SpecialMouseAction)
    case key(UInt8)
    case keyCombo(modifiers: KeyModifiers, key: UInt8)
    case media(MediaAction)
    case rapidFire(target: RapidFireTarget, repeats: UInt8, delayMs: Int)
    case macro(index: Int, repeatLoop: Bool, count: UInt16)
    case disabled
    case raw([UInt8])

    public func encode() -> [UInt8] {
        switch self {
        case .leftClick: return [0x81, 0, 0, 0]
        case .rightClick: return [0x82, 0, 0, 0]
        case .middleClick: return [0x83, 0, 0, 0]
        case .back: return [0x84, 0, 0, 0]
        case .forward: return [0x85, 0, 0, 0]
        case .special(let sp): return sp.bytes
        case .key(let code): return [0x90, 0x00, code, 0x00]
        case .keyCombo(let mods, let code):
            if mods.isEmpty {
                return [0x90, 0x00, code, 0x00]
            }
            return [0x8F, mods.rawValue, code, 0x00]
        case .media(let media): return [0x8E, 0x01, media.consumerByte, 0x00]
        case .rapidFire(let target, let repeats, let delayMs):
            let delayUnit = UInt8(max(0, min(255, delayMs / 10)))
            return [0x99, target.firmwareByte, repeats, delayUnit]
        case .macro(let index, let repeatLoop, let count):
            let idxByte = UInt8(max(0, min(14, index))) | (repeatLoop ? 0x80 : 0x00)
            let lo = UInt8(count & 0xFF)
            let hi = UInt8((count >> 8) & 0xFF)
            return [0x91, idxByte, lo, hi]
        case .disabled: return [0x00, 0x00, 0x00, 0x00]
        case .raw(let bytes):
            var out = Array(bytes.prefix(4))
            while out.count < 4 { out.append(0) }
            return out
        }
    }

    public static func decode(_ bytes: [UInt8]) -> ButtonAction {
        guard bytes.count >= 4 else { return .disabled }
        switch bytes[0] {
        case 0x00: return .disabled
        case 0x81: return .leftClick
        case 0x82: return .rightClick
        case 0x83: return .middleClick
        case 0x84: return .back
        case 0x85: return .forward
        case 0x88: return .special(.dpiCycle)
        case 0x89: return .special(.dpiDown)
        case 0x8A: return .special(.dpiUp)
        case 0x8B: return .special(.scrollUp)
        case 0x8C: return .special(.scrollDown)
        case 0x8D: return .special(.profileSwitch)
        case 0x97: return .special(.rateUp)
        case 0x98: return .special(.rateDown)
        case 0x9B where bytes[1] == 0x04: return .special(.ledModeSwitch)
        case 0x90:
            return .key(bytes[2])
        case 0x8F:
            return .keyCombo(modifiers: KeyModifiers(rawValue: bytes[1]), key: bytes[2])
        case 0x8E where bytes[1] == 0x01:
            if let m = MediaAction(consumerByte: bytes[2]) {
                return .media(m)
            }
            return .raw(Array(bytes.prefix(4)))
        case 0x99:
            return .rapidFire(
                target: RapidFireTarget(firmwareByte: bytes[1]),
                repeats: bytes[2],
                delayMs: Int(bytes[3]) * 10
            )
        case 0x91:
            let repeatLoop = (bytes[1] & 0x80) != 0
            let index = Int(bytes[1] & 0x7F)
            let count = UInt16(bytes[2]) | (UInt16(bytes[3]) << 8)
            return .macro(index: index, repeatLoop: repeatLoop, count: count)
        default:
            return .raw(Array(bytes.prefix(4)))
        }
    }

    public var shortLabel: String {
        shortLabel(style: .windows)
    }

    public func shortLabel(style: KeyboardLabelStyle) -> String {
        switch self {
        case .leftClick: return "Left Click"
        case .rightClick: return "Right Click"
        case .middleClick: return "Middle Click"
        case .back: return "Back"
        case .forward: return "Forward"
        case .special(let sp): return sp.displayName
        case .key(let code):
            let name = HIDKeycodes.name(for: code)
            return name == "enter" ? "↵" : name.uppercased()
        case .keyCombo(let mods, let code):
            let modParts = mods.displaySymbols(style: style)
            let rawName = HIDKeycodes.name(for: code)
            let keyStr = rawName == "enter" ? "↵" : rawName.uppercased()
            let combo = modParts.isEmpty ? keyStr : (modParts + [keyStr]).joined(separator: "+")
            if let friendly = M908Macro.friendlyShortcutName(for: combo) {
                return "\(friendly) (\(combo))"
            }
            return combo
        case .media(let m): return m.displayName
        case .rapidFire(let target, let repeats, _): return "Fire \(target.jsonName) ×\(repeats)"
        case .macro(let idx, let loop, _): return "Macro \(idx + 1)\(loop ? " ↻" : "")"
        case .disabled: return "Disabled"
        case .raw(let b): return "Raw \(b.map { String(format: "%02X", $0) }.joined(separator: " "))"
        }
    }
}
