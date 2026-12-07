import M908Core
import SwiftUI

struct ButtonInspectorView: View {
    @Bindable var appState: AppState

    private enum ActionKind: String, CaseIterable, Identifiable {
        case mouse = "Mouse Click"
        case key = "Keyboard Key / Shortcut"
        case media = "Media Control"
        case special = "DPI / Profile / Rate / LED"
        case rapidFire = "Rapid Fire"
        case macro = "Onboard Macro"
        case disabled = "Disabled"

        var id: String { rawValue }
    }

    private var slot: ButtonSlot { appState.selectedSlot }
    private var currentAction: ButtonAction {
        appState.selectedProfile.action(for: slot)
    }

    private var currentActionDescription: String {
        if case .macro(let idx, let repeatLoop, _) = currentAction,
           idx >= 0, idx < appState.config.macros.count {
            let desc = appState.config.macros[idx].summary(style: appState.keyboardStyle)
            return repeatLoop ? "\(desc) ↻" : desc
        }
        return currentAction.shortLabel(style: appState.keyboardStyle)
    }

    @State private var selectedKind: ActionKind = .key
    @State private var keyName: String = "a"
    @State private var modCmd = false
    @State private var modCtrl = false
    @State private var modOpt = false
    @State private var modShift = false
    @State private var mediaAction: MediaAction = .playPause
    @State private var specialAction: SpecialMouseAction = .dpiUp
    @State private var mouseClickOption: Int = 0 // 0=left, 1=right, 2=middle, 3=back, 4=forward
    @State private var rapidRepeats: Int = 3
    @State private var rapidDelayMs: Int = 10
    @State private var macroIndex: Int = 0
    @State private var macroRepeat: Bool = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(slot.displayName)
                        .font(.title3.bold())
                    Text("Current: \(currentActionDescription)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                Divider()

                Picker("Action Type", selection: $selectedKind) {
                    ForEach(ActionKind.allCases) { kind in
                        Text(kind.rawValue).tag(kind)
                    }
                }
                .pickerStyle(.menu)

                actionConfigForm

                Divider()

                HStack {
                    Button("Apply to Button") {
                        applyToSlot()
                    }
                    .accessibilityIdentifier("inspector.apply")
                    .buttonStyle(.borderedProminent)

                    Spacer()
                }

                if slot == .left {
                    Label("Keep at least one button mapped to Left Click.", systemImage: "shield.checkered")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            .padding(20)
        }
        .background(Color(nsColor: .controlBackgroundColor))
        .onAppear { syncFromCurrent() }
        .onChange(of: appState.selectedSlot) { _, _ in syncFromCurrent() }
        .onChange(of: appState.selectedProfileIndex) { _, _ in syncFromCurrent() }
    }

    @ViewBuilder
    private var actionConfigForm: some View {
        switch selectedKind {
        case .mouse:
            Picker("Mouse Function", selection: $mouseClickOption) {
                Text("Left Click").tag(0)
                Text("Right Click").tag(1)
                Text("Middle Click").tag(2)
                Text("Back (Mouse 4)").tag(3)
                Text("Forward (Mouse 5)").tag(4)
            }
            .pickerStyle(.radioGroup)

        case .key:
            VStack(alignment: .leading, spacing: 10) {
                Picker("Key", selection: $keyName) {
                    ForEach(HIDKeycodes.allKeyNames, id: \.self) { name in
                        Text(name.uppercased()).tag(name)
                    }
                }

                Text("Modifiers")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)

                HStack {
                    Toggle(appState.keyboardStyle == .windows ? "⊞ Win" : "⌘ Cmd", isOn: $modCmd)
                    Toggle(appState.keyboardStyle == .windows ? "Ctrl" : "⌃ Ctrl", isOn: $modCtrl)
                }
                HStack {
                    Toggle(appState.keyboardStyle == .windows ? "Alt" : "⌥ Opt", isOn: $modOpt)
                    Toggle("⇧ Shift", isOn: $modShift)
                }
            }

        case .media:
            Picker("Media Action", selection: $mediaAction) {
                ForEach(MediaAction.allCases, id: \.self) { m in
                    Text(m.displayName).tag(m)
                }
            }

        case .special:
            Picker("Special Function", selection: $specialAction) {
                ForEach(SpecialMouseAction.allCases, id: \.self) { s in
                    Text(s.displayName).tag(s)
                }
            }

        case .rapidFire:
            VStack(alignment: .leading, spacing: 8) {
                Stepper("Repeats: \(rapidRepeats)", value: $rapidRepeats, in: 1...50)
                Stepper("Delay: \(rapidDelayMs) ms", value: $rapidDelayMs, in: 10...500, step: 10)
            }

        case .macro:
            VStack(alignment: .leading, spacing: 8) {
                Picker("Macro", selection: $macroIndex) {
                    ForEach(0..<15, id: \.self) { idx in
                        let m = appState.config.macros[idx]
                        Text(m.events.isEmpty ? "Empty Slot (\(idx + 1))" : m.summary(style: appState.keyboardStyle)).tag(idx)
                    }
                }
                Toggle("Repeat while held", isOn: $macroRepeat)
            }

        case .disabled:
            Text("This button will do nothing when pressed.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func syncFromCurrent() {
        switch currentAction {
        case .leftClick: selectedKind = .mouse; mouseClickOption = 0
        case .rightClick: selectedKind = .mouse; mouseClickOption = 1
        case .middleClick: selectedKind = .mouse; mouseClickOption = 2
        case .back: selectedKind = .mouse; mouseClickOption = 3
        case .forward: selectedKind = .mouse; mouseClickOption = 4
        case .key(let code):
            selectedKind = .key
            keyName = HIDKeycodes.name(for: code)
            modCmd = false; modCtrl = false; modOpt = false; modShift = false
        case .keyCombo(let mods, let code):
            selectedKind = .key
            keyName = HIDKeycodes.name(for: code)
            modCmd = mods.contains(.cmd)
            modCtrl = mods.contains(.ctrl)
            modOpt = mods.contains(.alt)
            modShift = mods.contains(.shift)
        case .media(let m):
            selectedKind = .media
            mediaAction = m
        case .special(let sp):
            selectedKind = .special
            specialAction = sp
        case .rapidFire(_, let rep, let delay):
            selectedKind = .rapidFire
            rapidRepeats = Int(rep)
            rapidDelayMs = delay
        case .macro(let idx, let rep, _):
            selectedKind = .macro
            macroIndex = idx
            macroRepeat = rep
        case .disabled, .raw:
            selectedKind = .disabled
        }
    }

    private func applyToSlot() {
        let newAction: ButtonAction
        switch selectedKind {
        case .mouse:
            switch mouseClickOption {
            case 0: newAction = .leftClick
            case 1: newAction = .rightClick
            case 2: newAction = .middleClick
            case 3: newAction = .back
            default: newAction = .forward
            }
        case .key:
            let code = HIDKeycodes.code(for: keyName) ?? 0x04
            var mods = KeyModifiers()
            if modCmd { mods.insert(.cmd) }
            if modCtrl { mods.insert(.ctrl) }
            if modOpt { mods.insert(.alt) }
            if modShift { mods.insert(.shift) }
            newAction = mods.isEmpty ? .key(code) : .keyCombo(modifiers: mods, key: code)
        case .media:
            newAction = .media(mediaAction)
        case .special:
            newAction = .special(specialAction)
        case .rapidFire:
            newAction = .rapidFire(target: .leftClick, repeats: UInt8(rapidRepeats), delayMs: rapidDelayMs)
        case .macro:
            newAction = .macro(index: macroIndex, repeatLoop: macroRepeat, count: 1)
        case .disabled:
            newAction = .disabled
        }
        appState.config.profiles[appState.selectedProfileIndex].setAction(newAction, for: slot)
    }
}
