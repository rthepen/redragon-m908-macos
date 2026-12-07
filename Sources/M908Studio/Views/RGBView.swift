import M908Core
import SwiftUI

struct RGBView: View {
    @Bindable var appState: AppState

    private var led: LEDSettings {
        get { appState.config.profiles[appState.selectedProfileIndex].led }
    }

    private var swiftUIColor: Binding<Color> {
        Binding(
            get: {
                Color(
                    red: Double(led.color.r) / 255.0,
                    green: Double(led.color.g) / 255.0,
                    blue: Double(led.color.b) / 255.0
                )
            },
            set: { newColor in
                if let cg = newColor.resolve(in: EnvironmentValues()).cgColor as CGColor?,
                   let comps = cg.components, comps.count >= 3 {
                    let r = UInt8(max(0, min(255, Int((comps[0] * 255.0).rounded()))))
                    let g = UInt8(max(0, min(255, Int((comps[1] * 255.0).rounded()))))
                    let b = UInt8(max(0, min(255, Int((comps[2] * 255.0).rounded()))))
                    appState.config.profiles[appState.selectedProfileIndex].led.color = RGBColor(r: r, g: g, b: b)
                }
            }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("RGB Lighting — Profile \(appState.selectedProfileIndex + 1)")
                        .font(.title2.bold())
                    Text("Configure onboard LED mode, color, brightness, and animation speed.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                GroupBox("Effect & Color") {
                    VStack(alignment: .leading, spacing: 16) {
                        Picker("LED Mode", selection: Binding(
                            get: { led.mode },
                            set: { appState.config.profiles[appState.selectedProfileIndex].led.mode = $0 }
                        )) {
                            ForEach(LEDMode.allCases, id: \.self) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }

                        if led.mode.supportsColor {
                            HStack {
                                ColorPicker("LED Color", selection: swiftUIColor, supportsOpacity: false)
                                Spacer()
                                Text(led.color.hexString)
                                    .font(.system(.body, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                        }

                        if led.mode != .off {
                            Picker("Brightness", selection: Binding(
                                get: { led.brightness },
                                set: { appState.config.profiles[appState.selectedProfileIndex].led.brightness = $0 }
                            )) {
                                Text("Low (1)").tag(1)
                                Text("Medium (2)").tag(2)
                                Text("High (3)").tag(3)
                            }
                            .pickerStyle(.segmented)
                        }

                        if led.mode.supportsSpeed {
                            Stepper("Animation Speed: \(led.speed) / 8", value: Binding(
                                get: { led.speed },
                                set: { appState.config.profiles[appState.selectedProfileIndex].led.speed = $0 }
                            ), in: 1...8)
                        }
                    }
                    .padding(12)
                }

                Label(
                    "Note: Changes are staged locally until you click 'Write to Mouse' so onboard flash memory is not worn unnecessarily.",
                    systemImage: "info.circle"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(24)
        }
    }
}
