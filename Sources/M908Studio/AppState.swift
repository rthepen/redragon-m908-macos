import AppKit
import Foundation
import M908Core
import Observation
import SwiftUI

enum StudioSection: String, CaseIterable, Identifiable {
    case buttons = "Buttons"
    case dpiPolling = "DPI & Polling"
    case rgb = "RGB Lighting"
    case macros = "Macros"
    case inputTester = "Input Tester"
    case backupsJSON = "Backups & JSON"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .buttons: return "computermouse"
        case .dpiPolling: return "gauge.with.dots.needle.67percent"
        case .rgb: return "lightbulb.led"
        case .macros: return "keyboard"
        case .inputTester: return "cursorarrow.click.2"
        case .backupsJSON: return "externaldrive.badge.checkmark"
        }
    }
}

@MainActor
@Observable
final class AppState {
    var config: M908Config = M908Config()
    var hardwareConfig: M908Config = M908Config()
    var selectedProfileIndex: Int = 0
    var selectedSection: StudioSection = .buttons
    var selectedSlot: ButtonSlot = .side1
    var keyboardStyle: KeyboardLabelStyle = {
        if let raw = UserDefaults.standard.string(forKey: "keyboardLabelStyle"),
           let parsed = KeyboardLabelStyle(rawValue: raw) {
            return parsed
        }
        return .windows
    }() {
        didSet {
            UserDefaults.standard.set(keyboardStyle.rawValue, forKey: "keyboardLabelStyle")
        }
    }

    var isConnectedToHardware: Bool = false
    var isSimulated: Bool = true
    var deviceName: String = "Simulator Mode"
    var lastConnectionError: String?
    var isBusy: Bool = false

    var statusMessage: String?
    var errorMessage: String?

    var backups: [SavedBackupFile] = []
    var showingJSONImportSheet: Bool = false
    var showingWriteConfirmationSheet: Bool = false

    private let backupManager = BackupManager()
    private var transport: M908Transport = MockM908Transport()

    var pendingDiffs: [ConfigDiffItem] {
        ConfigDiff.diff(from: hardwareConfig, to: config)
    }

    var hasUnsavedChanges: Bool {
        !pendingDiffs.isEmpty
    }

    var hasFactoryBackup: Bool {
        !backups.isEmpty
    }

    var selectedProfile: M908Profile {
        get { config.profiles[selectedProfileIndex] }
        set { config.profiles[selectedProfileIndex] = newValue }
    }

    init() {
        refreshBackups()
        connectAndRead()
    }

    func connectAndRead() {
        isBusy = true
        errorMessage = nil
        lastConnectionError = nil

        if CommandLine.arguments.contains("--sim") {
            let mock = MockM908Transport()
            self.transport = mock
            self.isConnectedToHardware = false
            self.isSimulated = true
            self.deviceName = "M908 Simulator (--sim)"
            let loaded = (try? M908DeviceCodec.readConfig(from: mock)) ?? M908Config()
            self.config = loaded
            self.hardwareConfig = loaded
            self.statusMessage = "Running in Simulator Mode (--sim)."
            refreshBackups()
            isBusy = false
            return
        }

        do {
            let hw = try IOKitM908Transport()
            self.transport = hw
            self.isConnectedToHardware = true
            self.isSimulated = false
            self.deviceName = "\(hw.deviceInfo.productName) (04D9:FC4D)"
            let loaded = try M908DeviceCodec.readConfig(from: hw)
            self.config = loaded
            self.hardwareConfig = loaded
            self.selectedProfileIndex = loaded.activeProfile
            self.statusMessage = "Connected to Redragon Impact M908 (read-only sync complete)."
        } catch {
            // Fall back cleanly to Simulator Mode, but preserve exact reason
            let mock = MockM908Transport()
            self.transport = mock
            self.isConnectedToHardware = false
            self.isSimulated = true
            self.lastConnectionError = error.localizedDescription
            self.deviceName = "M908 Simulator (Fallback)"
            let loaded = (try? M908DeviceCodec.readConfig(from: mock)) ?? M908Config()
            self.config = loaded
            self.hardwareConfig = loaded
            self.statusMessage = "Simulator Mode — \(error.localizedDescription)"
        }
        refreshBackups()
        isBusy = false
    }

    func refreshBackups() {
        backups = backupManager.listBackups()
    }

    func createBackupNow() {
        isBusy = true
        errorMessage = nil
        do {
            let raw = try M908DeviceCodec.readRawBackup(from: transport)
            let url = try backupManager.saveBackup(raw, label: isSimulated ? "sim" : "manual")
            refreshBackups()
            statusMessage = "Backup saved: \(url.lastPathComponent)"
        } catch {
            errorMessage = error.localizedDescription
        }
        isBusy = false
    }

    func restoreBackup(_ file: SavedBackupFile) {
        isBusy = true
        errorMessage = nil
        do {
            let raw = try backupManager.loadBackup(at: file.url)
            try M908DeviceCodec.restoreRawBackup(raw, to: transport)
            let reloaded = try M908DeviceCodec.readConfig(from: transport)
            self.config = reloaded
            self.hardwareConfig = reloaded
            self.selectedProfileIndex = reloaded.activeProfile
            statusMessage = "Restored backup '\(file.url.lastPathComponent)' and verified."
        } catch {
            errorMessage = error.localizedDescription
        }
        isBusy = false
    }

    func discardChanges() {
        config = hardwareConfig
        statusMessage = "Discarded unsaved edits."
    }

    func writeToMouse(allowMissingLeftClick: Bool = false) {
        isBusy = true
        errorMessage = nil
        do {
            try SafeWriter.write(
                config: config,
                to: transport,
                backupManager: backupManager,
                allowMissingLeftClick: allowMissingLeftClick
            )
            self.hardwareConfig = config
            refreshBackups()
            showingWriteConfirmationSheet = false
            statusMessage = isSimulated
                ? "Written to Simulator and verified."
                : "Written to M908 onboard memory and verified byte-for-byte!"
        } catch {
            errorMessage = error.localizedDescription
        }
        isBusy = false
    }

    // MARK: - Gemini JSON Copy / Paste

    func copyJSON(scope: GeminiJSONCodec.ExportScope, withPrompt: Bool) {
        do {
            let text = withPrompt
                ? try GeminiJSONCodec.exportWithGeminiPrompt(config: config, scope: scope)
                : try GeminiJSONCodec.exportJSON(config: config, scope: scope, includeGuide: true)
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.setString(text, forType: .string)
            let scopeLabel = switch scope {
            case .full: "Full Config (5 profiles + macros)"
            case .singleProfile(let idx): "Profile \(idx + 1)"
            }
            statusMessage = "Copied \(scopeLabel)\(withPrompt ? " + Gemini prompt" : "") to clipboard."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func revealBackupsInFinder() {
        try? backupManager.ensureDirectory()
        NSWorkspace.shared.activateFileViewerSelecting([backupManager.directoryURL])
    }
}
