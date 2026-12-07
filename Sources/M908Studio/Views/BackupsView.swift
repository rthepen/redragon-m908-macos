import M908Core
import SwiftUI

struct BackupsView: View {
    @Bindable var appState: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Backups & Gemini JSON")
                        .font(.title2.bold())
                    Text("Create raw EEPROM snapshots, restore previous states, or export/import configurations with Gemini.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                // Gemini JSON Quick Actions
                GroupBox("Gemini JSON Workflow") {
                    HStack(spacing: 12) {
                        Button("Copy Full JSON (with _guide)") {
                            appState.copyJSON(scope: .full, withPrompt: false)
                        }
                        Button("Copy Profile \(appState.selectedProfileIndex + 1) JSON") {
                            appState.copyJSON(scope: .singleProfile(appState.selectedProfileIndex), withPrompt: false)
                        }
                        Button("Copy + Gemini Prompt") {
                            appState.copyJSON(scope: .full, withPrompt: true)
                        }
                        Spacer()
                        Button("Paste JSON...") {
                            appState.showingJSONImportSheet = true
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(8)
                }

                // Backups
                GroupBox("Saved Raw Backups") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Button("Create Backup Now") {
                                appState.createBackupNow()
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(appState.isBusy)

                            Button("Reveal Folder in Finder") {
                                appState.revealBackupsInFinder()
                            }

                            Spacer()

                            Button("Refresh") {
                                appState.refreshBackups()
                            }
                        }

                        if appState.backups.isEmpty {
                            Text("No backups saved yet. A factory backup is automatically created before your first write.")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .padding(.vertical, 8)
                        } else {
                            ForEach(appState.backups) { backup in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(backup.url.lastPathComponent)
                                            .font(.system(.body, design: .monospaced))
                                        Text("\(backup.deviceName) • \(backup.createdAt.formatted(date: .abbreviated, time: .shortened))")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button("Restore to Mouse") {
                                        appState.restoreBackup(backup)
                                    }
                                    .disabled(appState.isBusy)
                                }
                                .padding(.vertical, 4)
                                Divider()
                            }
                        }
                    }
                    .padding(8)
                }
            }
            .padding(24)
        }
    }
}
