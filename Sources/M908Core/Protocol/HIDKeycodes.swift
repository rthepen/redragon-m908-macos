import Foundation

/// Bidirectional USB HID Usage ID (Page 0x07 Keyboard/Keypad) <-> human-readable key name table.
public enum HIDKeycodes {
    public struct KeyEntry: Sendable, Hashable {
        public let name: String
        public let code: UInt8
        public let aliases: [String]
    }

    public static let keys: [KeyEntry] = [
        // Letters
        KeyEntry(name: "a", code: 0x04, aliases: []),
        KeyEntry(name: "b", code: 0x05, aliases: []),
        KeyEntry(name: "c", code: 0x06, aliases: []),
        KeyEntry(name: "d", code: 0x07, aliases: []),
        KeyEntry(name: "e", code: 0x08, aliases: []),
        KeyEntry(name: "f", code: 0x09, aliases: []),
        KeyEntry(name: "g", code: 0x0A, aliases: []),
        KeyEntry(name: "h", code: 0x0B, aliases: []),
        KeyEntry(name: "i", code: 0x0C, aliases: []),
        KeyEntry(name: "j", code: 0x0D, aliases: []),
        KeyEntry(name: "k", code: 0x0E, aliases: []),
        KeyEntry(name: "l", code: 0x0F, aliases: []),
        KeyEntry(name: "m", code: 0x10, aliases: []),
        KeyEntry(name: "n", code: 0x11, aliases: []),
        KeyEntry(name: "o", code: 0x12, aliases: []),
        KeyEntry(name: "p", code: 0x13, aliases: []),
        KeyEntry(name: "q", code: 0x14, aliases: []),
        KeyEntry(name: "r", code: 0x15, aliases: []),
        KeyEntry(name: "s", code: 0x16, aliases: []),
        KeyEntry(name: "t", code: 0x17, aliases: []),
        KeyEntry(name: "u", code: 0x18, aliases: []),
        KeyEntry(name: "v", code: 0x19, aliases: []),
        KeyEntry(name: "w", code: 0x1A, aliases: []),
        KeyEntry(name: "x", code: 0x1B, aliases: []),
        KeyEntry(name: "y", code: 0x1C, aliases: []),
        KeyEntry(name: "z", code: 0x1D, aliases: []),

        // Number row
        KeyEntry(name: "1", code: 0x1E, aliases: []),
        KeyEntry(name: "2", code: 0x1F, aliases: []),
        KeyEntry(name: "3", code: 0x20, aliases: []),
        KeyEntry(name: "4", code: 0x21, aliases: []),
        KeyEntry(name: "5", code: 0x22, aliases: []),
        KeyEntry(name: "6", code: 0x23, aliases: []),
        KeyEntry(name: "7", code: 0x24, aliases: []),
        KeyEntry(name: "8", code: 0x25, aliases: []),
        KeyEntry(name: "9", code: 0x26, aliases: []),
        KeyEntry(name: "0", code: 0x27, aliases: []),

        // Control & editing
        KeyEntry(name: "enter", code: 0x28, aliases: ["return"]),
        KeyEntry(name: "escape", code: 0x29, aliases: ["esc"]),
        KeyEntry(name: "backspace", code: 0x2A, aliases: ["bs"]),
        KeyEntry(name: "tab", code: 0x2B, aliases: []),
        KeyEntry(name: "space", code: 0x2C, aliases: ["spacebar"]),
        KeyEntry(name: "minus", code: 0x2D, aliases: ["-", "hyphen"]),
        KeyEntry(name: "equal", code: 0x2E, aliases: ["=", "equals", "equal_sign"]),
        KeyEntry(name: "left_bracket", code: 0x2F, aliases: ["[", "open_bracket"]),
        KeyEntry(name: "right_bracket", code: 0x30, aliases: ["]", "close_bracket"]),
        KeyEntry(name: "backslash", code: 0x31, aliases: ["\\"]),
        KeyEntry(name: "semicolon", code: 0x33, aliases: [";"]),
        KeyEntry(name: "quote", code: 0x34, aliases: ["'", "apostrophe"]),
        KeyEntry(name: "grave", code: 0x35, aliases: ["`", "tilde", "backtick"]),
        KeyEntry(name: "comma", code: 0x36, aliases: [","]),
        KeyEntry(name: "period", code: 0x37, aliases: [".", "dot"]),
        KeyEntry(name: "slash", code: 0x38, aliases: ["/", "forward_slash"]),
        KeyEntry(name: "caps_lock", code: 0x39, aliases: ["capslock"]),

        // Function keys F1-F12
        KeyEntry(name: "f1", code: 0x3A, aliases: []),
        KeyEntry(name: "f2", code: 0x3B, aliases: []),
        KeyEntry(name: "f3", code: 0x3C, aliases: []),
        KeyEntry(name: "f4", code: 0x3D, aliases: []),
        KeyEntry(name: "f5", code: 0x3E, aliases: []),
        KeyEntry(name: "f6", code: 0x3F, aliases: []),
        KeyEntry(name: "f7", code: 0x40, aliases: []),
        KeyEntry(name: "f8", code: 0x41, aliases: []),
        KeyEntry(name: "f9", code: 0x42, aliases: []),
        KeyEntry(name: "f10", code: 0x43, aliases: []),
        KeyEntry(name: "f11", code: 0x44, aliases: []),
        KeyEntry(name: "f12", code: 0x45, aliases: []),

        // Navigation & system
        KeyEntry(name: "print_screen", code: 0x46, aliases: ["prtsc"]),
        KeyEntry(name: "scroll_lock", code: 0x47, aliases: []),
        KeyEntry(name: "pause", code: 0x48, aliases: []),
        KeyEntry(name: "insert", code: 0x49, aliases: ["ins"]),
        KeyEntry(name: "home", code: 0x4A, aliases: []),
        KeyEntry(name: "page_up", code: 0x4B, aliases: ["pgup"]),
        KeyEntry(name: "delete", code: 0x4C, aliases: ["del", "forward_delete"]),
        KeyEntry(name: "end", code: 0x4D, aliases: []),
        KeyEntry(name: "page_down", code: 0x4E, aliases: ["pgdn"]),
        KeyEntry(name: "right", code: 0x4F, aliases: ["right_arrow"]),
        KeyEntry(name: "left", code: 0x50, aliases: ["left_arrow"]),
        KeyEntry(name: "down", code: 0x51, aliases: ["down_arrow"]),
        KeyEntry(name: "up", code: 0x52, aliases: ["up_arrow"]),

        // Keypad
        KeyEntry(name: "num_lock", code: 0x53, aliases: []),
        KeyEntry(name: "kp_slash", code: 0x54, aliases: ["numpad_divide"]),
        KeyEntry(name: "kp_asterisk", code: 0x55, aliases: ["numpad_multiply"]),
        KeyEntry(name: "kp_minus", code: 0x56, aliases: ["numpad_minus"]),
        KeyEntry(name: "kp_plus", code: 0x57, aliases: ["numpad_plus"]),
        KeyEntry(name: "kp_enter", code: 0x58, aliases: ["numpad_enter"]),
        KeyEntry(name: "kp_1", code: 0x59, aliases: ["numpad_1"]),
        KeyEntry(name: "kp_2", code: 0x5A, aliases: ["numpad_2"]),
        KeyEntry(name: "kp_3", code: 0x5B, aliases: ["numpad_3"]),
        KeyEntry(name: "kp_4", code: 0x5C, aliases: ["numpad_4"]),
        KeyEntry(name: "kp_5", code: 0x5D, aliases: ["numpad_5"]),
        KeyEntry(name: "kp_6", code: 0x5E, aliases: ["numpad_6"]),
        KeyEntry(name: "kp_7", code: 0x5F, aliases: ["numpad_7"]),
        KeyEntry(name: "kp_8", code: 0x60, aliases: ["numpad_8"]),
        KeyEntry(name: "kp_9", code: 0x61, aliases: ["numpad_9"]),
        KeyEntry(name: "kp_0", code: 0x62, aliases: ["numpad_0"]),
        KeyEntry(name: "kp_dot", code: 0x63, aliases: ["numpad_dot"]),

        // Extended Function keys F13-F24
        KeyEntry(name: "f13", code: 0x68, aliases: []),
        KeyEntry(name: "f14", code: 0x69, aliases: []),
        KeyEntry(name: "f15", code: 0x6A, aliases: []),
        KeyEntry(name: "f16", code: 0x6B, aliases: []),
        KeyEntry(name: "f17", code: 0x6C, aliases: []),
        KeyEntry(name: "f18", code: 0x6D, aliases: []),
        KeyEntry(name: "f19", code: 0x6E, aliases: []),
        KeyEntry(name: "f20", code: 0x6F, aliases: []),
        KeyEntry(name: "f21", code: 0x70, aliases: []),
        KeyEntry(name: "f22", code: 0x71, aliases: []),
        KeyEntry(name: "f23", code: 0x72, aliases: []),
        KeyEntry(name: "f24", code: 0x73, aliases: []),

        // Modifier keys (when used as standalone keys in macros/bindings)
        KeyEntry(name: "left_ctrl", code: 0xE0, aliases: ["lctrl"]),
        KeyEntry(name: "left_shift", code: 0xE1, aliases: ["lshift"]),
        KeyEntry(name: "left_alt", code: 0xE2, aliases: ["lalt", "left_option"]),
        KeyEntry(name: "left_cmd", code: 0xE3, aliases: ["lcmd", "left_gui", "left_meta", "left_win"]),
        KeyEntry(name: "right_ctrl", code: 0xE4, aliases: ["rctrl"]),
        KeyEntry(name: "right_shift", code: 0xE5, aliases: ["rshift"]),
        KeyEntry(name: "right_alt", code: 0xE6, aliases: ["ralt", "right_option"]),
        KeyEntry(name: "right_cmd", code: 0xE7, aliases: ["rcmd", "right_gui", "right_meta", "right_win"]),
    ]

    public static func code(for name: String) -> UInt8? {
        let normalized = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let hex = normalized.stripPrefix("0x"), let byte = UInt8(hex, radix: 16) {
            return byte
        }
        return keys.first(where: { $0.name == normalized || $0.aliases.contains(normalized) })?.code
    }

    public static func name(for code: UInt8) -> String {
        keys.first(where: { $0.code == code })?.name ?? String(format: "0x%02X", code)
    }

    public static var allKeyNames: [String] {
        keys.map(\.name)
    }
}

private extension String {
    func stripPrefix(_ prefix: String) -> String? {
        guard hasPrefix(prefix) else { return nil }
        return String(dropFirst(prefix.count))
    }
}

/// Media consumer usage codes (Page 0x0C) supported in `8E 01 <usage> 00`.
public enum MediaAction: String, Codable, CaseIterable, Sendable {
    case playPause = "play_pause"
    case stop = "stop"
    case nextTrack = "next_track"
    case previousTrack = "previous_track"
    case volumeUp = "volume_up"
    case volumeDown = "volume_down"
    case mute = "mute"

    public var consumerByte: UInt8 {
        switch self {
        case .playPause: return 0xCD
        case .stop: return 0xB7
        case .nextTrack: return 0xB5
        case .previousTrack: return 0xB6
        case .volumeUp: return 0xE9
        case .volumeDown: return 0xEA
        case .mute: return 0xE2
        }
    }

    public init?(consumerByte: UInt8) {
        switch consumerByte {
        case 0xCD: self = .playPause
        case 0xB7: self = .stop
        case 0xB5: self = .nextTrack
        case 0xB6: self = .previousTrack
        case 0xE9: self = .volumeUp
        case 0xEA: self = .volumeDown
        case 0xE2: self = .mute
        default: return nil
        }
    }

    public var displayName: String {
        switch self {
        case .playPause: return "Play / Pause"
        case .stop: return "Stop"
        case .nextTrack: return "Next Track"
        case .previousTrack: return "Previous Track"
        case .volumeUp: return "Volume Up"
        case .volumeDown: return "Volume Down"
        case .mute: return "Mute"
        }
    }
}
