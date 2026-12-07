import M908Core
import SwiftUI

struct WriteConfirmationSheet: View {
    @Bindable var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var allowMissingLeftClick: Bool = false

    private var validationErrors: [M908ValidationError] {
        SafetyValidator.validate(appState.config, allowMissingLeftClick: allowMissingLeftClick)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Confirm Write to M908 Onboard Memory")
                .font(.title2.bold())

            HStack(spacing: 12) {
                Image(systemName: appState.hasFactoryBackup ? "checkmark.shield.fill" : "shield.lefthalf.filled")
                    .foregroundStyle(appState.hasFactoryBackup ? .green : .orange)
                Text(
                    appState.hasFactoryBackup
                    ? "Backup verified. Changes will be read back and verified byte-for-byte after writing."
                    : "An automatic raw factory backup will be created before writing."
                )
                .font(.callout)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.secondary.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 8))

            Text("Changes to write (\(appState.pendingDiffs.count)):")
                .font(.headline)

            List(appState.pendingDiffs) { item in
                HStack {
                    Text(item.category)
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                        .frame(width: 75, alignment: .leading)
                    Text(item.description)
                        .font(.callout)
                }
            }
            .frame(minHeight: 180)

            if !validationErrors.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(validationErrors, id: \.localizedDescription) { err in
                        Label(err.localizedDescription, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                            .font(.callout)
                    }
                    if validationErrors.contains(where: {
                        if case .missingLeftClick = $0 { return true }
                        return false
                    }) {
                        Toggle("Override left-click safety guard (not recommended)", isOn: $allowMissingLeftClick)
                            .font(.caption)
                    }
                }
            }

            HStack {
                Button("Cancel") {
                    dismiss()
                }
                Spacer()
                Button(appState.isBusy ? "Writing & Verifying..." : "Write & Verify") {
                    appState.writeToMouse(allowMissingLeftClick: allowMissingLeftClick)
                }
                .buttonStyle(.borderedProminent)
                .disabled(appState.isBusy || !validationErrors.isEmpty || appState.pendingDiffs.isEmpty)
            }
        }
        .padding(24)
        .frame(minWidth: 560, minHeight: 420)
    }
}
