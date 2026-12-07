import M908Core
import SwiftUI

struct MacroEditorView: View {
    @Bindable var appState: AppState
    @State private var selectedMacroIndex: Int = 0
    @State private var newKeyName: String = "a"
    @State private var newDelayMs: Int = 20

    private var macro: M908Macro {
        appState.config.macros[selectedMacroIndex]
    }

    var body: some View {
        HSplitView {
            // Left: 15 Macro Slots
            List(0..<15, id: \.self, selection: $selectedMacroIndex) { idx in
                let m = appState.config.macros[idx]
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Macro \(idx + 1)")
                            .fontWeight(selectedMacroIndex == idx ? .semibold : .regular)
                        if !m.events.isEmpty {
                            Text(m.summary)
                                .font(.caption2)
                                .foregroundStyle(Color.accentColor)
                                .lineLimit(1)
                        }
                    }
                    Spacer()
                    Text("\(m.events.count)/\(M908MemoryMap.maxMacroEvents)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .tag(idx)
            }
            .frame(minWidth: 190, maxWidth: 230)

            // Right: Event Timeline Editor
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Macro \(selectedMacroIndex + 1)")
                            .font(.title2.bold())
                        Text("\(macro.events.count) of \(M908MemoryMap.maxMacroEvents) max onboard events")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Clear All", role: .destructive) {
                        appState.config.macros[selectedMacroIndex].events.removeAll()
                    }
                    .disabled(macro.events.isEmpty)
                }

                // Quick add controls
                GroupBox("Add Event") {
                    HStack(spacing: 12) {
                        Picker("Key", selection: $newKeyName) {
                            ForEach(HIDKeycodes.allKeyNames, id: \.self) { name in
                                Text(name.uppercased()).tag(name)
                            }
                        }
                        .frame(width: 170)

                        Button("Add Key Press (Down + Up)") {
                            if let code = HIDKeycodes.code(for: newKeyName) {
                                appendEvent(.keyDown(code))
                                appendEvent(.delay(ms: newDelayMs))
                                appendEvent(.keyUp(code))
                            }
                        }
                        .disabled(macro.events.count + 3 > M908MemoryMap.maxMacroEvents)

                        Divider().frame(height: 20)

                        Stepper("Delay: \(newDelayMs) ms", value: $newDelayMs, in: 10...5000, step: 10)
                            .frame(width: 175)

                        Button("Add Delay") {
                            appendEvent(.delay(ms: newDelayMs))
                        }
                        .disabled(macro.events.count + 1 > M908MemoryMap.maxMacroEvents)
                    }
                    .padding(6)
                }

                List {
                    ForEach(Array(macro.events.enumerated()), id: \.offset) { idx, event in
                        HStack {
                            Text("\(idx + 1).")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 28, alignment: .trailing)
                            Text(event.displayString)
                                .font(.system(.body, design: .monospaced))
                            Spacer()
                            Button {
                                appState.config.macros[selectedMacroIndex].events.remove(at: idx)
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
            .padding(24)
        }
    }

    private func appendEvent(_ event: MacroEvent) {
        guard appState.config.macros[selectedMacroIndex].events.count < M908MemoryMap.maxMacroEvents else { return }
        appState.config.macros[selectedMacroIndex].events.append(event)
    }
}
