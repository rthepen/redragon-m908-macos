import M908Core
import SwiftUI

@main
struct M908StudioApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            MainView(appState: appState)
                .frame(minWidth: 1100, minHeight: 720)
        }
        .commands {
            CommandGroup(after: .newItem) {
                Button("Read from Mouse") {
                    appState.connectAndRead()
                }
                .keyboardShortcut("r", modifiers: [.command])

                Button("Create Raw Backup Now") {
                    appState.createBackupNow()
                }
                .keyboardShortcut("b", modifiers: [.command, .shift])

                Divider()

                Button("Copy Full JSON (with _guide)") {
                    appState.copyJSON(scope: .full, withPrompt: false)
                }

                Button("Copy Active Profile JSON (with _guide)") {
                    appState.copyJSON(scope: .singleProfile(appState.selectedProfileIndex), withPrompt: false)
                }

                Button("Copy with Gemini Prompt") {
                    appState.copyJSON(scope: .full, withPrompt: true)
                }

                Button("Paste / Import JSON...") {
                    appState.showingJSONImportSheet = true
                }
                .keyboardShortcut("v", modifiers: [.command, .shift])
            }
        }
    }
}
