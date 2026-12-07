import Foundation

public enum MacroMouseButton: String, Codable, CaseIterable, Sendable {
    case left
    case right
    case middle

    public var firmwareByte: UInt8 {
        switch self {
        case .left: return 0x01
        case .right: return 0x02
        case .middle: return 0x04
        }
    }

    public init?(firmwareByte: UInt8) {
        switch firmwareByte {
        case 0x01: self = .left
        case 0x02: self = .right
        case 0x04: self = .middle
        default: return nil
        }
    }
}

/// A single 3-byte event inside an M908 onboard macro slot.
public enum MacroEvent: Equatable, Sendable, Identifiable {
    case keyDown(UInt8)
    case keyUp(UInt8)
    case mouseDown(MacroMouseButton)
    case mouseUp(MacroMouseButton)
    case delay(ms: Int) // Multiple of 10 ms (min 10 ms)

    public var id: String {
        switch self {
        case .keyDown(let c): return "kd-\(c)"
        case .keyUp(let c): return "ku-\(c)"
        case .mouseDown(let b): return "md-\(b.rawValue)"
        case .mouseUp(let b): return "mu-\(b.rawValue)"
        case .delay(let ms): return "d-\(ms)"
        }
    }

    public func encode() -> [UInt8] {
        switch self {
        case .keyDown(let code): return [0x84, code, 0x00]
        case .keyUp(let code): return [0x04, code, 0x00]
        case .mouseDown(let btn): return [0x81, btn.firmwareByte, 0x00]
        case .mouseUp(let btn): return [0x01, btn.firmwareByte, 0x00]
        case .delay(let ms):
            let units = UInt16(max(1, min(65535, ms / 10)))
            return [0x06, UInt8(units & 0xFF), UInt8((units >> 8) & 0xFF)]
        }
    }

    public static func decode(_ bytes: [UInt8]) -> MacroEvent? {
        guard bytes.count >= 3 else { return nil }
        switch bytes[0] {
        case 0x00: return nil
        case 0x84: return .keyDown(bytes[1])
        case 0x04: return .keyUp(bytes[1])
        case 0x81:
            guard let btn = MacroMouseButton(firmwareByte: bytes[1]) else { return nil }
            return .mouseDown(btn)
        case 0x01:
            guard let btn = MacroMouseButton(firmwareByte: bytes[1]) else { return nil }
            return .mouseUp(btn)
        case 0x06:
            let units = Int(bytes[1]) | (Int(bytes[2]) << 8)
            return .delay(ms: max(10, units * 10))
        default:
            return nil
        }
    }

    public var displayString: String {
        switch self {
        case .keyDown(let c): return "Key Down: \(HIDKeycodes.name(for: c).uppercased())"
        case .keyUp(let c): return "Key Up: \(HIDKeycodes.name(for: c).uppercased())"
        case .mouseDown(let b): return "Mouse Down: \(b.rawValue.capitalized)"
        case .mouseUp(let b): return "Mouse Up: \(b.rawValue.capitalized)"
        case .delay(let ms): return "Delay \(ms) ms"
        }
    }
}

public struct M908Macro: Equatable, Sendable, Identifiable {
    public let index: Int // 0..14
    public var events: [MacroEvent]

    public var id: Int { index }

    public init(index: Int, events: [MacroEvent] = []) {
        self.index = index
        self.events = events
    }

    /// Human-readable summary of what this macro fires (e.g. "Copy (⊞+C)" or "Type \"./ship.sh\"").
    public var summary: String {
        summary(style: .windows)
    }

    public func summary(style: KeyboardLabelStyle) -> String {
        guard !events.isEmpty else { return "Empty macro" }

        var activeMods: [String] = []
        var parts: [String] = []
        var typedChars: [String] = []
        var onlyPlainTyping = true

        for ev in events {
            switch ev {
            case .keyDown(let code):
                let name = HIDKeycodes.name(for: code)
                if let mod = Self.modifierSymbol(for: name, style: style) {
                    onlyPlainTyping = false
                    if !activeMods.contains(mod) { activeMods.append(mod) }
                } else {
                    if let ch = Self.printableChar(for: name), activeMods.isEmpty {
                        typedChars.append(ch)
                    } else {
                        onlyPlainTyping = false
                    }
                    let keyLabel = name == "enter" ? "↵" : name.uppercased()
                    if activeMods.isEmpty {
                        parts.append(keyLabel)
                    } else {
                        parts.append((activeMods + [keyLabel]).joined(separator: "+"))
                    }
                }
            case .keyUp(let code):
                let name = HIDKeycodes.name(for: code)
                if let mod = Self.modifierSymbol(for: name, style: style) {
                    activeMods.removeAll { $0 == mod }
                }
            case .mouseDown(let btn):
                onlyPlainTyping = false
                parts.append("Mouse \(btn.rawValue.capitalized)")
            case .mouseUp, .delay:
                break
            }
        }

        if onlyPlainTyping && typedChars.count >= 2 {
            let text = typedChars.joined()
            return "Type \"\(text)\""
        }

        if parts.isEmpty {
            return "\(events.count) event(s)"
        }

        if parts.count == 1, let friendly = Self.friendlyShortcutName(for: parts[0]) {
            return "\(friendly) (\(parts[0]))"
        }

        if parts.count == 2,
           let f1 = Self.friendlyShortcutName(for: parts[0]),
           let f2 = Self.friendlyShortcutName(for: parts[1]) {
            return "\(f1) & \(f2) (\(parts[0]) → \(parts[1]))"
        }

        let preview = parts.prefix(3).joined(separator: " → ")
        return parts.count > 3 ? "\(preview) … (\(events.count) ev)" : preview
    }

    private static func printableChar(for keyName: String) -> String? {
        if keyName.count == 1 { return keyName }
        switch keyName {
        case "period": return "."
        case "slash": return "/"
        case "minus": return "-"
        case "equal": return "="
        case "space": return " "
        case "comma": return ","
        case "semicolon": return ";"
        case "quote": return "'"
        case "backslash": return "\\"
        case "left_bracket": return "["
        case "right_bracket": return "]"
        case "grave": return "`"
        default: return nil
        }
    }

    public static func friendlyShortcutName(for combo: String) -> String? {
        switch combo {
        case "⌘+C", "⊞+C": return "Copy"
        case "⌘+V", "⊞+V": return "Paste"
        case "⌘+X", "⊞+X": return "Cut"
        case "⌘+Z", "⊞+Z": return "Undo"
        case "⌘+Y", "⊞+Y": return "Redo"
        case "⌘+A", "⊞+A": return "Select All"
        case "⌘+S", "⊞+S": return "Save"
        case "⌘+F", "⊞+F": return "Find"
        case "⌘+SPACE", "⊞+SPACE": return "Spotlight"
        case "⌘+TAB", "⊞+TAB": return "App Switcher"
        case "⌃+⌘+⇧+4", "Ctrl+⊞+⇧+4": return "Screenshot"
        case "⇧+⌘+C", "⇧+⊞+C": return "Maccy"
        case "⌥+⇧+D", "Alt+⇧+D": return "Chrome Debug"
        case "⌥+⇧+W", "Alt+⇧+W": return "Close Other Tabs"
        case "⌥+⇧+L", "Alt+⇧+L": return "Copy Debug Log"
        case "⌥+⇧+S", "Alt+⇧+S": return "Speak Selection"
        case "⌘+BACKSPACE", "⊞+BACKSPACE": return "Move to Trash"
        case "⌃+M", "Ctrl+M": return "Record Audio"
        default: return nil
        }
    }

    private static func modifierSymbol(for keyName: String, style: KeyboardLabelStyle) -> String? {
        switch style {
        case .windows:
            switch keyName {
            case "left_cmd", "right_cmd": return "⊞"
            case "left_ctrl", "right_ctrl": return "Ctrl"
            case "left_alt", "right_alt": return "Alt"
            case "left_shift", "right_shift": return "⇧"
            default: return nil
            }
        case .mac:
            switch keyName {
            case "left_cmd", "right_cmd": return "⌘"
            case "left_ctrl", "right_ctrl": return "⌃"
            case "left_alt", "right_alt": return "⌥"
            case "left_shift", "right_shift": return "⇧"
            default: return nil
            }
        }
    }

    public func encodeSlotBytes() -> [UInt8] {
        var buffer = [UInt8](repeating: 0, count: M908MemoryMap.macroSlotBytes)
        for (i, event) in events.prefix(M908MemoryMap.maxMacroEvents).enumerated() {
            let encoded = event.encode()
            buffer[i * 3] = encoded[0]
            buffer[i * 3 + 1] = encoded[1]
            buffer[i * 3 + 2] = encoded[2]
        }
        return buffer
    }

    public static func decodeSlotBytes(index: Int, _ bytes: [UInt8]) -> M908Macro {
        var events: [MacroEvent] = []
        let count = min(M908MemoryMap.maxMacroEvents, bytes.count / 3)
        for i in 0..<count {
            let slice = Array(bytes[(i * 3)..<(i * 3 + 3)])
            if slice[0] == 0x00 { break }
            if let ev = MacroEvent.decode(slice) {
                events.append(ev)
            }
        }
        return M908Macro(index: index, events: events)
    }
}
