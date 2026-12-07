import M908Core
import SwiftUI

struct DPIPollingView: View {
    @Bindable var appState: AppState

    private var profile: M908Profile {
        appState.config.profiles[appState.selectedProfileIndex]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("DPI & Polling Rate — Profile \(profile.index + 1)")
                        .font(.title2.bold())
                    Text("PAW3327 sensor supports 93 discrete steps from 100 to 12,400 DPI.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                // Polling Rate
                GroupBox("USB Polling Rate") {
                    Picker("Polling Rate", selection: Binding(
                        get: { profile.pollingRate },
                        set: { appState.config.profiles[appState.selectedProfileIndex].pollingRate = $0 }
                    )) {
                        ForEach(PollingRate.allCases, id: \.self) { rate in
                            Text("\(rate.rawValue) Hz").tag(rate)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(8)
                }

                // Active DPI Stage
                GroupBox("Active DPI Stage") {
                    Picker("Active Stage", selection: Binding(
                        get: { profile.activeDPIStage },
                        set: { appState.config.profiles[appState.selectedProfileIndex].activeDPIStage = $0 }
                    )) {
                        ForEach(0..<5, id: \.self) { stageIdx in
                            Text("Stage \(stageIdx + 1)").tag(stageIdx)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(8)
                }

                // 5 DPI Stages
                GroupBox("DPI Stages (1–5)") {
                    VStack(spacing: 14) {
                        ForEach(0..<5, id: \.self) { i in
                            dpiStageRow(index: i)
                            if i < 4 { Divider() }
                        }
                    }
                    .padding(10)
                }
            }
            .padding(24)
        }
    }

    private func dpiStageRow(index i: Int) -> some View {
        let stage = profile.dpiStages[i]
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Toggle("Stage \(i + 1)", isOn: Binding(
                    get: { stage.enabled },
                    set: { appState.config.profiles[appState.selectedProfileIndex].dpiStages[i].enabled = $0 }
                ))
                .font(.headline)

                Spacer()

                Text(stage.xDPI == stage.yDPI ? "\(stage.xDPI) DPI" : "X: \(stage.xDPI) / Y: \(stage.yDPI) DPI")
                    .font(.system(.body, design: .monospaced).bold())
                    .foregroundStyle(stage.enabled ? Color.accentColor : Color.secondary)
            }

            HStack(spacing: 16) {
                Text("X:")
                    .font(.caption.bold())
                    .frame(width: 18)
                Slider(
                    value: Binding(
                        get: { Double(stage.xDPI) },
                        set: { val in
                            let snapped = DPITable.snap(Int(val))
                            appState.config.profiles[appState.selectedProfileIndex].dpiStages[i].xDPI = snapped
                            if stage.isLinked {
                                appState.config.profiles[appState.selectedProfileIndex].dpiStages[i].yDPI = snapped
                            }
                        }
                    ),
                    in: 100...12400
                )
                .disabled(!stage.enabled)

                Text("Y:")
                    .font(.caption.bold())
                    .frame(width: 18)
                Slider(
                    value: Binding(
                        get: { Double(stage.yDPI) },
                        set: { val in
                            let snapped = DPITable.snap(Int(val))
                            appState.config.profiles[appState.selectedProfileIndex].dpiStages[i].yDPI = snapped
                        }
                    ),
                    in: 100...12400
                )
                .disabled(!stage.enabled)
            }
        }
    }
}
