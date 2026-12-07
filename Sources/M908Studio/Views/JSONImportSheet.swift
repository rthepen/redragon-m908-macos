import AppKit
import M908Core
import SwiftUI

struct JSONImportSheet: View {
    @Bindable var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var rawText: String = ""
    @State private var validationError: String?
    @State private var parsedConfig: M908Config?
    @State private var previewDiffs: [ConfigDiffItem] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Paste / Import Gemini JSON")
                        .font(.title2.bold())
                    Text("Markdown code fences (```json ... ```) are stripped automatically.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Paste from Clipboard") {
                    if let str = NSPasteboard.general.string(forType: .string) {
                        rawText = str
                        validateNow()
                    }
                }
            }

            HSplitView {
                VStack(alignment: .leading, spacing: 8) {
                    Text("JSON Input")
                        .font(.headline)
                    TextEditor(text: $rawText)
                        .font(.system(.caption, design: .monospaced))
                        .border(Color.secondary.opacity(0.3))
                        .onChange(of: rawText) { _, _ in
                            validateNow()
                        }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Validation & Diff Preview")
                        .font(.headline)

                    if let err = validationError {
                        Label(err, systemImage: "xmark.octagon.fill")
                            .foregroundStyle(.red)
                            .font(.callout)
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.red.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    } else if parsedConfig != nil {
                        if previewDiffs.isEmpty {
                            Label("Valid JSON — no differences from current mouse state.", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                                .padding()
                        } else {
                            List(previewDiffs) { diff in
                                HStack {
                                    Text(diff.category)
                                        .font(.caption.bold())
                                        .foregroundStyle(.secondary)
                                        .frame(width: 70, alignment: .leading)
                                    Text(diff.description)
                                        .font(.callout)
                                }
                            }
                        }
                    } else {
                        Text("Paste JSON on the left to preview changes.")
                            .foregroundStyle(.secondary)
                            .padding()
                    }
                    Spacer()
                }
                .frame(minWidth: 320)
            }

            HStack {
                Button("Cancel") {
                    dismiss()
                }
                Spacer()
                Button("Stage in Editor") {
                    if let cfg = parsedConfig {
                        appState.config = cfg
                        appState.statusMessage = "Imported JSON into editor (\(previewDiffs.count) pending change(s))."
                        dismiss()
                    }
                }
                .disabled(parsedConfig == nil)

                Button("Stage & Write to Mouse") {
                    if let cfg = parsedConfig {
                        appState.config = cfg
                        dismiss()
                        appState.showingWriteConfirmationSheet = true
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(parsedConfig == nil || previewDiffs.isEmpty)
            }
        }
        .padding(24)
        .frame(minWidth: 820, minHeight: 540)
        .onAppear {
            if rawText.isEmpty, let clip = NSPasteboard.general.string(forType: .string), clip.contains("{") {
                rawText = clip
                validateNow()
            }
        }
    }

    private func validateNow() {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            validationError = nil
            parsedConfig = nil
            previewDiffs = []
            return
        }

        do {
            let result = try GeminiJSONCodec.importJSON(trimmed, baseConfig: appState.config)
            var candidate = appState.config
            switch result {
            case .full(let cfg):
                candidate = cfg
            case .singleProfile(let prof):
                candidate.profiles[prof.index] = prof
            }

            let errs = SafetyValidator.validate(candidate)
            if !errs.isEmpty {
                validationError = errs.compactMap(\.errorDescription).joined(separator: "\n")
                parsedConfig = nil
                previewDiffs = []
                return
            }

            validationError = nil
            parsedConfig = candidate
            previewDiffs = ConfigDiff.diff(from: appState.hardwareConfig, to: candidate)
        } catch {
            validationError = error.localizedDescription
            parsedConfig = nil
            previewDiffs = []
        }
    }
}
