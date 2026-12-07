import Foundation

/// Gemini-friendly JSON encoder/decoder with embedded `_guide` documentation,
/// automatic markdown code-fence stripping, and strict validation.
public enum GeminiJSONCodec {
    public enum ExportScope: Sendable {
        case full
        case singleProfile(Int) // 0..4
    }

    // MARK: - Export

    public static func exportJSON(config: M908Config, scope: ExportScope = .full, includeGuide: Bool = true) throws -> String {
        var root: [String: Any] = [:]

        if includeGuide {
            root["_guide"] = buildGuide()
        }

        switch scope {
        case .full:
            root["schema"] = "m908-studio-v1"
            root["scope"] = "full"
            root["active_profile"] = config.activeProfile + 1
            root["profiles"] = config.profiles.map { encodeProfile($0) }
            root["macros"] = config.macros.filter { !$0.events.isEmpty }.map { encodeMacro($0) }
        case .singleProfile(let index):
            let clamped = max(0, min(4, index))
            root["schema"] = "m908-studio-v1"
            root["scope"] = "single_profile"
            root["profile"] = encodeProfile(config.profiles[clamped])
        }

        let data = try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    /// Copies JSON plus an optional Gemini prompt wrapper.
    public static func exportWithGeminiPrompt(config: M908Config, scope: ExportScope) throws -> String {
        let json = try exportJSON(config: config, scope: scope, includeGuide: true)
        return """
        Here is my current Redragon Impact M908 mouse configuration in M908 Studio JSON format.
        Please read the `_guide` section carefully and modify the configuration according to my request below.
        Return ONLY valid JSON matching the exact schema (keep all required fields and valid values).

        My request:
        [DESCRIBE YOUR DESIRED BUTTONS / DPI / RGB / MACROS HERE]

        ```json
        \(json)
        ```
        """
    }

    // MARK: - Import / Parse

    public enum ImportResult: Equatable, Sendable {
        case full(M908Config)
        case singleProfile(M908Profile)
    }

    /// Strips markdown code fences (```json ... ```) and parses + validates JSON.
    public static func importJSON(_ rawText: String, baseConfig: M908Config = M908Config()) throws -> ImportResult {
        let cleaned = stripMarkdownCodeFences(rawText)
        guard let data = cleaned.data(using: .utf8) else {
            throw M908ValidationError.invalidJSON("Text is not valid UTF-8.")
        }

        let obj: Any
        do {
            obj = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        } catch {
            throw M908ValidationError.invalidJSON(error.localizedDescription)
        }

        guard let dict = obj as? [String: Any] else {
            throw M908ValidationError.invalidJSON("Root value must be a JSON object.")
        }

        // Detect scope: single profile vs full config
        if let profileDict = dict["profile"] as? [String: Any] {
            let prof = try decodeProfile(profileDict, fallbackIndex: baseConfig.activeProfile)
            return .singleProfile(prof)
        }

        // Also allow pasting a bare profile object directly
        if dict["buttons"] != nil && dict["profiles"] == nil {
            let prof = try decodeProfile(dict, fallbackIndex: baseConfig.activeProfile)
            return .singleProfile(prof)
        }

        // Full config
        var config = baseConfig
        if let active = dict["active_profile"] as? Int {
            guard (1...5).contains(active) else { throw M908ValidationError.invalidProfileIndex(active) }
            config.activeProfile = active - 1
        }

        guard let profilesArray = dict["profiles"] as? [[String: Any]] else {
            throw M908ValidationError.missingField("profiles")
        }

        var updatedProfiles = config.profiles
        for pDict in profilesArray {
            let decoded = try decodeProfile(pDict, fallbackIndex: nil)
            updatedProfiles[decoded.index] = decoded
        }
        config.profiles = updatedProfiles

        if let macrosArray = dict["macros"] as? [[String: Any]] {
            var updatedMacros = (0..<M908MemoryMap.macroCount).map { M908Macro(index: $0) }
            for mDict in macrosArray {
                let decoded = try decodeMacro(mDict)
                updatedMacros[decoded.index] = decoded
            }
            config.macros = updatedMacros
        }

        return .full(config)
    }

    public static func stripMarkdownCodeFences(_ input: String) -> String {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if let openFence = text.range(of: "```"),
           let closeFence = text.range(of: "```", options: .backwards),
           openFence.lowerBound != closeFence.lowerBound {
            let afterOpen = text[openFence.upperBound...]
            if let firstNewline = afterOpen.firstIndex(of: "\n") {
                let start = afterOpen.index(after: firstNewline)
                if start <= closeFence.lowerBound {
                    text = String(text[start..<closeFence.lowerBound])
                }
            }
        } else if let firstBrace = text.firstIndex(of: "{"),
                  let lastBrace = text.lastIndex(of: "}"),
                  firstBrace <= lastBrace {
            text = String(text[firstBrace...lastBrace])
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Private Encoding Helpers

    private static func encodeProfile(_ profile: M908Profile) -> [String: Any] {
        var buttonsDict: [String: Any] = [:]
        for slot in ButtonSlot.allCases {
            buttonsDict[slot.jsonKey] = encodeButtonAction(profile.action(for: slot))
        }

        return [
            "profile_number": profile.index + 1,
            "polling_rate_hz": profile.pollingRate.rawValue,
            "active_dpi_stage": profile.activeDPIStage + 1,
            "dpi_stages": profile.dpiStages.map { stage in
                [
                    "stage": stage.index + 1,
                    "enabled": stage.enabled,
                    "x_dpi": stage.xDPI,
                    "y_dpi": stage.yDPI,
                ] as [String: Any]
            },
            "led": [
                "mode": profile.led.mode.rawValue,
                "color": profile.led.color.hexString,
                "brightness": profile.led.brightness,
                "speed": profile.led.speed,
            ] as [String: Any],
            "buttons": buttonsDict,
        ]
    }

    private static func encodeButtonAction(_ action: ButtonAction) -> [String: Any] {
        switch action {
        case .leftClick: return ["type": "left_click"]
        case .rightClick: return ["type": "right_click"]
        case .middleClick: return ["type": "middle_click"]
        case .back: return ["type": "back"]
        case .forward: return ["type": "forward"]
        case .special(let sp): return ["type": sp.rawValue]
        case .key(let code):
            return ["type": "key", "key": HIDKeycodes.name(for: code)]
        case .keyCombo(let mods, let code):
            return [
                "type": "key_combo",
                "modifiers": mods.names,
                "key": HIDKeycodes.name(for: code),
            ]
        case .media(let m):
            return ["type": "media", "action": m.rawValue]
        case .rapidFire(let target, let repeats, let delayMs):
            return [
                "type": "rapid_fire",
                "target": target.jsonName,
                "repeats": Int(repeats),
                "delay_ms": delayMs,
            ]
        case .macro(let idx, let repeatLoop, let count):
            return [
                "type": "macro",
                "macro_index": idx + 1,
                "repeat": repeatLoop,
                "count": Int(count),
            ]
        case .disabled:
            return ["type": "disabled"]
        case .raw(let bytes):
            return [
                "type": "raw",
                "bytes": bytes.map { String(format: "%02X", $0) },
            ]
        }
    }

    private static func encodeMacro(_ macro: M908Macro) -> [String: Any] {
        let events: [[String: Any]] = macro.events.map { ev in
            switch ev {
            case .keyDown(let c): return ["event": "key_down", "key": HIDKeycodes.name(for: c)]
            case .keyUp(let c): return ["event": "key_up", "key": HIDKeycodes.name(for: c)]
            case .mouseDown(let b): return ["event": "mouse_down", "button": b.rawValue]
            case .mouseUp(let b): return ["event": "mouse_up", "button": b.rawValue]
            case .delay(let ms): return ["event": "delay", "ms": ms]
            }
        }
        return [
            "macro_index": macro.index + 1,
            "events": events,
        ]
    }

    // MARK: - Private Decoding Helpers

    private static func decodeProfile(_ dict: [String: Any], fallbackIndex: Int?) throws -> M908Profile {
        let index: Int
        if let num = dict["profile_number"] as? Int {
            guard (1...5).contains(num) else { throw M908ValidationError.invalidProfileIndex(num) }
            index = num - 1
        } else if let fallback = fallbackIndex {
            index = fallback
        } else {
            throw M908ValidationError.missingField("profile_number")
        }

        var profile = M908Profile(index: index)

        if let hz = dict["polling_rate_hz"] as? Int {
            guard let rate = PollingRate(rawValue: hz) else {
                throw M908ValidationError.invalidPollingRate(hz)
            }
            profile.pollingRate = rate
        }

        if let activeStage = dict["active_dpi_stage"] as? Int {
            guard (1...5).contains(activeStage) else {
                throw M908ValidationError.invalidJSON("active_dpi_stage must be 1..5")
            }
            profile.activeDPIStage = activeStage - 1
        }

        if let stagesArray = dict["dpi_stages"] as? [[String: Any]] {
            var stages = profile.dpiStages
            for sDict in stagesArray {
                guard let stageNum = sDict["stage"] as? Int, (1...5).contains(stageNum) else {
                    throw M908ValidationError.invalidJSON("Each dpi_stage must have 'stage' between 1 and 5.")
                }
                let sIdx = stageNum - 1
                let enabled = (sDict["enabled"] as? Bool) ?? true
                let xDPI = (sDict["x_dpi"] as? Int) ?? stages[sIdx].xDPI
                let yDPI = (sDict["y_dpi"] as? Int) ?? xDPI
                guard DPITable.isValid(xDPI) else { throw M908ValidationError.invalidDPI(xDPI) }
                guard DPITable.isValid(yDPI) else { throw M908ValidationError.invalidDPI(yDPI) }
                stages[sIdx] = DPIStage(index: sIdx, enabled: enabled, xDPI: xDPI, yDPI: yDPI)
            }
            profile.dpiStages = stages
        }

        if let ledDict = dict["led"] as? [String: Any] {
            var led = profile.led
            if let modeStr = ledDict["mode"] as? String {
                guard let mode = LEDMode(rawValue: modeStr.lowercased()) else {
                    throw M908ValidationError.invalidLEDMode(modeStr)
                }
                led.mode = mode
            }
            if let hex = ledDict["color"] as? String {
                guard let color = RGBColor(hex: hex) else {
                    throw M908ValidationError.invalidColorHex(hex)
                }
                led.color = color
            }
            if let b = ledDict["brightness"] as? Int {
                guard (1...3).contains(b) else { throw M908ValidationError.invalidBrightness(b) }
                led.brightness = b
            }
            if let s = ledDict["speed"] as? Int {
                guard (1...8).contains(s) else { throw M908ValidationError.invalidSpeed(s) }
                led.speed = s
            }
            profile.led = led
        }

        if let buttonsDict = dict["buttons"] as? [String: Any] {
            for (slotKey, actionVal) in buttonsDict {
                guard let slot = ButtonSlot(jsonKey: slotKey) else {
                    throw M908ValidationError.invalidButtonSlot(slotKey)
                }
                guard let actionDict = actionVal as? [String: Any] else {
                    throw M908ValidationError.invalidJSON("Button '\(slotKey)' must be a JSON object.")
                }
                let action = try decodeButtonAction(actionDict)
                profile.setAction(action, for: slot)
            }
        }

        return profile
    }

    private static func decodeButtonAction(_ dict: [String: Any]) throws -> ButtonAction {
        guard let type = (dict["type"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else {
            throw M908ValidationError.missingField("type")
        }

        switch type {
        case "left_click": return .leftClick
        case "right_click": return .rightClick
        case "middle_click": return .middleClick
        case "back": return .back
        case "forward": return .forward
        case "disabled": return .disabled
        case "key":
            guard let keyStr = dict["key"] as? String else { throw M908ValidationError.missingField("key") }
            guard let code = HIDKeycodes.code(for: keyStr) else { throw M908ValidationError.invalidKeyName(keyStr) }
            return .key(code)
        case "key_combo":
            guard let keyStr = dict["key"] as? String else { throw M908ValidationError.missingField("key") }
            guard let code = HIDKeycodes.code(for: keyStr) else { throw M908ValidationError.invalidKeyName(keyStr) }
            let modStrings = (dict["modifiers"] as? [String]) ?? []
            let mods = try KeyModifiers.from(names: modStrings)
            return .keyCombo(modifiers: mods, key: code)
        case "media":
            guard let actStr = dict["action"] as? String else { throw M908ValidationError.missingField("action") }
            guard let media = MediaAction(rawValue: actStr.lowercased()) else {
                throw M908ValidationError.invalidMediaAction(actStr)
            }
            return .media(media)
        case "rapid_fire":
            let targetStr = (dict["target"] as? String) ?? "left_click"
            let target: RapidFireTarget
            switch targetStr.lowercased() {
            case "left_click", "left": target = .leftClick
            case "right_click", "right": target = .rightClick
            case "middle_click", "middle": target = .middleClick
            default:
                guard let code = HIDKeycodes.code(for: targetStr) else {
                    throw M908ValidationError.invalidKeyName(targetStr)
                }
                target = .key(code)
            }
            let repeats = UInt8(max(1, min(255, (dict["repeats"] as? Int) ?? 3)))
            let delayMs = max(10, min(2550, (dict["delay_ms"] as? Int) ?? 10))
            return .rapidFire(target: target, repeats: repeats, delayMs: delayMs)
        case "macro":
            guard let idx = dict["macro_index"] as? Int else { throw M908ValidationError.missingField("macro_index") }
            guard (1...15).contains(idx) else { throw M908ValidationError.invalidMacroIndex(idx) }
            let rep = (dict["repeat"] as? Bool) ?? false
            let cnt = UInt16(max(1, min(65535, (dict["count"] as? Int) ?? 1)))
            return .macro(index: idx - 1, repeatLoop: rep, count: cnt)
        case "raw":
            if let hexArr = dict["bytes"] as? [String] {
                let bytes = hexArr.compactMap { UInt8($0, radix: 16) }
                return .raw(bytes)
            }
            return .disabled
        default:
            if let sp = SpecialMouseAction(rawValue: type) {
                return .special(sp)
            }
            throw M908ValidationError.invalidActionType(type)
        }
    }

    private static func decodeMacro(_ dict: [String: Any]) throws -> M908Macro {
        guard let idx = dict["macro_index"] as? Int else { throw M908ValidationError.missingField("macro_index") }
        guard (1...15).contains(idx) else { throw M908ValidationError.invalidMacroIndex(idx) }
        guard let rawEvents = dict["events"] as? [[String: Any]] else {
            throw M908ValidationError.missingField("events")
        }
        if rawEvents.count > M908MemoryMap.maxMacroEvents {
            throw M908ValidationError.macroTooLong(index: idx, count: rawEvents.count)
        }

        var events: [MacroEvent] = []
        for evDict in rawEvents {
            guard let kind = (evDict["event"] as? String)?.lowercased() else {
                throw M908ValidationError.missingField("event")
            }
            switch kind {
            case "key_down":
                guard let k = evDict["key"] as? String else { throw M908ValidationError.missingField("key") }
                guard let c = HIDKeycodes.code(for: k) else { throw M908ValidationError.invalidKeyName(k) }
                events.append(.keyDown(c))
            case "key_up":
                guard let k = evDict["key"] as? String else { throw M908ValidationError.missingField("key") }
                guard let c = HIDKeycodes.code(for: k) else { throw M908ValidationError.invalidKeyName(k) }
                events.append(.keyUp(c))
            case "mouse_down":
                guard let b = evDict["button"] as? String, let btn = MacroMouseButton(rawValue: b.lowercased()) else {
                    throw M908ValidationError.invalidJSON("Invalid mouse_down button (expected left, right, middle).")
                }
                events.append(.mouseDown(btn))
            case "mouse_up":
                guard let b = evDict["button"] as? String, let btn = MacroMouseButton(rawValue: b.lowercased()) else {
                    throw M908ValidationError.invalidJSON("Invalid mouse_up button (expected left, right, middle).")
                }
                events.append(.mouseUp(btn))
            case "delay":
                let ms = (evDict["ms"] as? Int) ?? 10
                events.append(.delay(ms: max(10, ms)))
            default:
                throw M908ValidationError.invalidJSON("Unknown macro event '\(kind)'.")
            }
        }
        return M908Macro(index: idx - 1, events: events)
    }

    // MARK: - Embedded Gemini Guide

    private static func buildGuide() -> [String: Any] {
        [
            "description": "Configuration schema for Redragon Impact M908 (04d9:fc4d) via M908 Studio.",
            "rules": [
                "Always keep at least one button (usually 'left') mapped to { \"type\": \"left_click\" }.",
                "All profile numbers are 1..5. Active DPI stage is 1..5. Macro indices are 1..15.",
                "Valid DPI values: 100 to 6200 in steps of 100, and 6400 to 12400 in steps of 200.",
                "Valid polling_rate_hz: 125, 250, 500, or 1000.",
                "You may omit unchanged profiles or macros when editing, or return the complete JSON."
            ],
            "button_slots": ButtonSlot.allCases.map(\.jsonKey),
            "button_action_types": [
                "left_click / right_click / middle_click / back / forward / disabled",
                "dpi_cycle / dpi_up / dpi_down / scroll_up / scroll_down / profile_switch / rate_up / rate_down / led_mode_switch",
                "key: { \"type\": \"key\", \"key\": \"a\" }",
                "key_combo: { \"type\": \"key_combo\", \"modifiers\": [\"cmd\", \"shift\"], \"key\": \"z\" }",
                "media: { \"type\": \"media\", \"action\": \"play_pause | stop | next_track | previous_track | volume_up | volume_down | mute\" }",
                "rapid_fire: { \"type\": \"rapid_fire\", \"target\": \"left_click | <key>\", \"repeats\": 3, \"delay_ms\": 10 }",
                "macro: { \"type\": \"macro\", \"macro_index\": 1, \"repeat\": false, \"count\": 1 }"
            ],
            "valid_modifiers": ["cmd", "ctrl", "opt", "shift"],
            "valid_led_modes": LEDMode.allCases.map(\.rawValue),
            "led_limits": "color: #RRGGBB hex string, brightness: 1..3, speed: 1..8",
            "macro_events": [
                "{ \"event\": \"key_down\", \"key\": \"a\" }",
                "{ \"event\": \"delay\", \"ms\": 20 }",
                "{ \"event\": \"key_up\", \"key\": \"a\" }",
                "{ \"event\": \"mouse_down\", \"button\": \"left | right | middle\" }",
                "{ \"event\": \"mouse_up\", \"button\": \"left | right | middle\" }"
            ],
            "example_keys": ["a..z", "0..9", "f1..f24", "enter", "escape", "tab", "space", "backspace", "delete", "up", "down", "left", "right", "minus", "equal", "left_bracket", "right_bracket", "slash", "comma", "period"]
        ]
    }
}
