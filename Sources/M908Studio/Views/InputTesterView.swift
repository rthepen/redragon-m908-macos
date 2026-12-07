import AppKit
import SwiftUI

struct CapturedInputEvent: Identifiable, Equatable {
    let id = UUID()
    let timestamp: Date
    let category: String // "Mouse", "Scroll", "Keyboard", "Modifiers"
    let label: String
    let details: String
    let modifiers: String
}

struct InputTesterView: View {
    @State private var events: [CapturedInputEvent] = []
    @State private var isPaused: Bool = false
    @State private var interceptKeysInWindow: Bool = true
    @State private var showKeyUp: Bool = false

    @State private var localMonitor: Any?
    @State private var globalMonitor: Any?

    private var latestEvent: CapturedInputEvent? {
        events.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Live Input Tester (Mouse & Keyboard)")
                        .font(.title2.bold())
                    Text("Click any mouse button, scroll, or press any keyboard/side-button key to verify what macOS receives.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("Trap Keys in Window", isOn: $interceptKeysInWindow)
                    .help("Prevents keys like Cmd+W, Tab, or Space from triggering window actions while testing.")
                Toggle("Show Key Up", isOn: $showKeyUp)
                Button(isPaused ? "Resume" : "Pause") {
                    isPaused.toggle()
                }
                Button("Clear") {
                    events.removeAll()
                }
                .disabled(events.isEmpty)
            }

            // Latest Event Highlight Card
            GroupBox("Latest Input") {
                HStack(spacing: 20) {
                    if let latest = latestEvent {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(latest.category.uppercased())
                                .font(.caption.bold())
                                .foregroundStyle(Color.accentColor)
                            Text(latest.label)
                                .font(.system(size: 28, weight: .bold, design: .rounded))
                            Text(latest.details)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if !latest.modifiers.isEmpty {
                            Text(latest.modifiers)
                                .font(.title3.monospaced())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.accentColor.opacity(0.15))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    } else {
                        Text("Waiting for mouse click, scroll, or key press...")
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 14)
                        Spacer()
                    }
                }
                .padding(10)
            }

            // Event History Log
            List(events) { ev in
                HStack(spacing: 12) {
                    Text(ev.timestamp.formatted(date: .omitted, time: .standard))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 72, alignment: .leading)

                    Text(ev.category)
                        .font(.caption.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(badgeColor(for: ev.category).opacity(0.15))
                        .foregroundStyle(badgeColor(for: ev.category))
                        .clipShape(Capsule())
                        .frame(width: 82, alignment: .center)

                    Text(ev.label)
                        .font(.system(.body, design: .monospaced).bold())
                        .frame(minWidth: 150, alignment: .leading)

                    if !ev.modifiers.isEmpty {
                        Text(ev.modifiers)
                            .font(.caption.monospaced())
                            .foregroundStyle(Color.accentColor)
                    }

                    Spacer()

                    Text(ev.details)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
        }
        .padding(24)
        .onAppear { startMonitoring() }
        .onDisappear { stopMonitoring() }
    }

    private func badgeColor(for category: String) -> Color {
        switch category {
        case "Mouse": return .blue
        case "Scroll": return .teal
        case "Keyboard": return .purple
        default: return .orange
        }
    }

    private func startMonitoring() {
        stopMonitoring()

        let mask: NSEvent.EventTypeMask = [
            .leftMouseDown, .rightMouseDown, .otherMouseDown,
            .scrollWheel,
            .keyDown, .keyUp, .flagsChanged,
        ]

        localMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { event in
            record(event)
            if interceptKeysInWindow && (event.type == .keyDown || event.type == .keyUp) {
                return nil
            }
            return event
        }

        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { event in
            record(event)
        }
    }

    private func stopMonitoring() {
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
            self.globalMonitor = nil
        }
    }

    private func record(_ event: NSEvent) {
        guard !isPaused else { return }

        let modStr = formatModifiers(event.modifierFlags)
        let captured: CapturedInputEvent?

        switch event.type {
        case .leftMouseDown:
            captured = CapturedInputEvent(
                timestamp: Date(),
                category: "Mouse",
                label: "Left Click",
                details: "buttonNumber=0, clickCount=\(event.clickCount)",
                modifiers: modStr
            )
        case .rightMouseDown:
            captured = CapturedInputEvent(
                timestamp: Date(),
                category: "Mouse",
                label: "Right Click",
                details: "buttonNumber=1, clickCount=\(event.clickCount)",
                modifiers: modStr
            )
        case .otherMouseDown:
            let btn = event.buttonNumber
            let name = btn == 2 ? "Middle Click" : (btn == 3 ? "Mouse 4 (Back)" : (btn == 4 ? "Mouse 5 (Forward)" : "Mouse Button \(btn + 1)"))
            captured = CapturedInputEvent(
                timestamp: Date(),
                category: "Mouse",
                label: name,
                details: "buttonNumber=\(btn), clickCount=\(event.clickCount)",
                modifiers: modStr
            )
        case .scrollWheel:
            let dy = event.scrollingDeltaY
            let dx = event.scrollingDeltaX
            let dir = abs(dy) >= abs(dx) ? (dy > 0 ? "Scroll Up" : (dy < 0 ? "Scroll Down" : "Scroll")) : (dx > 0 ? "Scroll Left" : "Scroll Right")
            captured = CapturedInputEvent(
                timestamp: Date(),
                category: "Scroll",
                label: dir,
                details: String(format: "dX=%.1f dY=%.1f", dx, dy),
                modifiers: modStr
            )
        case .keyDown:
            let chars = readableKeyName(event)
            captured = CapturedInputEvent(
                timestamp: Date(),
                category: "Keyboard",
                label: "Key Down: \(chars)",
                details: "keyCode=\(event.keyCode) (0x\(String(event.keyCode, radix: 16, uppercase: true)))",
                modifiers: modStr
            )
        case .keyUp:
            guard showKeyUp else { return }
            let chars = readableKeyName(event)
            captured = CapturedInputEvent(
                timestamp: Date(),
                category: "Keyboard",
                label: "Key Up: \(chars)",
                details: "keyCode=\(event.keyCode) (0x\(String(event.keyCode, radix: 16, uppercase: true)))",
                modifiers: modStr
            )
        case .flagsChanged:
            let label = modStr.isEmpty ? "Modifiers Released" : "Modifiers: \(modStr)"
            captured = CapturedInputEvent(
                timestamp: Date(),
                category: "Modifiers",
                label: label,
                details: "keyCode=\(event.keyCode)",
                modifiers: modStr
            )
        default:
            captured = nil
        }

        if let captured {
            events.insert(captured, at: 0)
            if events.count > 100 {
                events.removeLast(events.count - 100)
            }
        }
    }

    private func formatModifiers(_ flags: NSEvent.ModifierFlags) -> String {
        var parts: [String] = []
        if flags.contains(.command) { parts.append("⌘ Cmd") }
        if flags.contains(.control) { parts.append("⌃ Ctrl") }
        if flags.contains(.option) { parts.append("⌥ Opt") }
        if flags.contains(.shift) { parts.append("⇧ Shift") }
        return parts.joined(separator: " + ")
    }

    private func readableKeyName(_ event: NSEvent) -> String {
        switch event.keyCode {
        case 36: return "Return"
        case 48: return "Tab"
        case 49: return "Space"
        case 51: return "Backspace"
        case 53: return "Escape"
        case 117: return "Forward Delete"
        case 123: return "Left Arrow"
        case 124: return "Right Arrow"
        case 125: return "Down Arrow"
        case 126: return "Up Arrow"
        case 122: return "F1"
        case 120: return "F2"
        case 99: return "F3"
        case 118: return "F4"
        case 96: return "F5"
        case 97: return "F6"
        case 98: return "F7"
        case 100: return "F8"
        case 101: return "F9"
        case 109: return "F10"
        case 103: return "F11"
        case 111: return "F12"
        default:
            let s = (event.charactersIgnoringModifiers ?? "").trimmingCharacters(in: .controlCharacters)
            return s.isEmpty ? "Key(\(event.keyCode))" : s.uppercased()
        }
    }
}
