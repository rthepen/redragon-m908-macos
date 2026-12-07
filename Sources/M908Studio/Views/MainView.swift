import M908Core
import SwiftUI

struct MainView: View {
    @Bindable var appState: AppState

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            VStack(spacing: 0) {
                statusBanners
                detailContent
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    appState.connectAndRead()
                } label: {
                    Label("Read", systemImage: "arrow.clockwise")
                }
                .accessibilityIdentifier("toolbar.read")
                .help("Re-read configuration from mouse")
                .disabled(appState.isBusy)

                Menu {
                    Button("Copy Full Config JSON (with _guide)") {
                        appState.copyJSON(scope: .full, withPrompt: false)
                    }
                    Button("Copy Profile \(appState.selectedProfileIndex + 1) JSON (with _guide)") {
                        appState.copyJSON(scope: .singleProfile(appState.selectedProfileIndex), withPrompt: false)
                    }
                    Divider()
                    Button("Copy Full Config + Gemini Prompt") {
                        appState.copyJSON(scope: .full, withPrompt: true)
                    }
                    Button("Copy Profile \(appState.selectedProfileIndex + 1) + Gemini Prompt") {
                        appState.copyJSON(scope: .singleProfile(appState.selectedProfileIndex), withPrompt: true)
                    }
                } label: {
                    Label("Copy JSON", systemImage: "doc.on.doc")
                }
                .help("Copy configuration JSON with _guide for Gemini")

                Button {
                    appState.showingJSONImportSheet = true
                } label: {
                    Label("Paste JSON", systemImage: "doc.on.clipboard")
                }
                .accessibilityIdentifier("toolbar.pasteJSON")
                .help("Paste & validate JSON from Gemini")

                if appState.hasUnsavedChanges {
                    Button("Discard") {
                        appState.discardChanges()
                    }
                    .accessibilityIdentifier("toolbar.discard")
                    .foregroundStyle(.secondary)
                }

                Button {
                    appState.showingWriteConfirmationSheet = true
                } label: {
                    Label(
                        appState.hasUnsavedChanges ? "Write (\(appState.pendingDiffs.count))" : "Write to Mouse",
                        systemImage: "square.and.arrow.down.on.square"
                    )
                }
                .accessibilityIdentifier("toolbar.write")
                .buttonStyle(.borderedProminent)
                .disabled(appState.isBusy || !appState.hasUnsavedChanges)
            }
        }
        .sheet(isPresented: $appState.showingJSONImportSheet) {
            JSONImportSheet(appState: appState)
        }
        .sheet(isPresented: $appState.showingWriteConfirmationSheet) {
            WriteConfirmationSheet(appState: appState)
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Connection Header
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(appState.isConnectedToHardware ? Color.green : Color.orange)
                        .frame(width: 9, height: 9)
                    Text(appState.isConnectedToHardware ? "M908 Connected" : "Simulator Mode")
                        .font(.headline)
                }
                Text(appState.deviceName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding()

            Divider()

            List {
                Section("Onboard Profiles") {
                    ForEach(0..<5, id: \.self) { idx in
                        HStack {
                            Button {
                                appState.selectedProfileIndex = idx
                            } label: {
                                HStack {
                                    Image(systemName: appState.selectedProfileIndex == idx ? "largecircle.fill.circle" : "circle")
                                        .foregroundStyle(appState.selectedProfileIndex == idx ? Color.accentColor : Color.secondary)
                                    Text("Profile \(idx + 1)")
                                        .fontWeight(appState.selectedProfileIndex == idx ? .semibold : .regular)
                                    Spacer()
                                    if appState.config.activeProfile == idx {
                                        Text("ACTIVE")
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.accentColor.opacity(0.15))
                                            .foregroundStyle(Color.accentColor)
                                            .clipShape(Capsule())
                                    }
                                }
                            }
                            .buttonStyle(.plain)

                            if appState.config.activeProfile != idx {
                                Button("Set Active") {
                                    appState.config.activeProfile = idx
                                }
                                .font(.caption2)
                                .buttonStyle(.borderless)
                                .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("Configuration") {
                    ForEach(StudioSection.allCases) { section in
                        Button {
                            appState.selectedSection = section
                        } label: {
                            Label(section.rawValue, systemImage: section.systemImage)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 3)
                                .fontWeight(appState.selectedSection == section ? .semibold : .regular)
                                .foregroundStyle(appState.selectedSection == section ? Color.accentColor : Color.primary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("section.\(section.rawValue)")
                        .accessibilityLabel(section.rawValue)
                    }
                }

                Section("Keyboard Display") {
                    Picker("Layout", selection: $appState.keyboardStyle) {
                        ForEach(KeyboardLabelStyle.allCases, id: \.self) { style in
                            Text(style.displayName).tag(style)
                        }
                    }
                    .pickerStyle(.menu)
                }
            }
            .listStyle(.sidebar)

            Divider()

            VStack(alignment: .leading, spacing: 4) {
                Text("Unofficial open-source tool")
                    .font(.caption2.bold())
                    .foregroundStyle(.secondary)
                Text("Writes to M908 onboard flash via reverse-engineered HID protocol. Use at your own risk.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .padding(12)
        }
        .navigationSplitViewColumnWidth(min: 230, ideal: 255)
    }

    @ViewBuilder
    private var statusBanners: some View {
        if let err = appState.errorMessage {
            HStack {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                Text(err)
                    .font(.callout)
                Spacer()
                Button("Dismiss") { appState.errorMessage = nil }
                    .buttonStyle(.borderless)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(Color.red.opacity(0.12))
        } else if let msg = appState.statusMessage {
            HStack {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text(msg)
                    .font(.callout)
                Spacer()
                if appState.lastConnectionError?.contains("0xE00002E2") == true {
                    Button("Open Input Monitoring Settings") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.bordered)
                }
                Button("Dismiss") { appState.statusMessage = nil }
                    .buttonStyle(.borderless)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(Color.green.opacity(0.10))
        }
    }

    @ViewBuilder
    private var detailContent: some View {
        switch appState.selectedSection {
        case .buttons:
            HSplitView {
                MouseDiagramView(appState: appState)
                    .frame(minWidth: 520, maxWidth: .infinity, maxHeight: .infinity)
                ButtonInspectorView(appState: appState)
                    .frame(minWidth: 320, idealWidth: 360, maxWidth: 420, maxHeight: .infinity)
            }
        case .dpiPolling:
            DPIPollingView(appState: appState)
        case .rgb:
            RGBView(appState: appState)
        case .macros:
            MacroEditorView(appState: appState)
        case .inputTester:
            InputTesterView(keyboardStyle: appState.keyboardStyle)
        case .backupsJSON:
            BackupsView(appState: appState)
        }
    }
}
