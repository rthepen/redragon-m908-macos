import AppKit
import Foundation
import M908Core

@main
struct M908CTL {
    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        guard let cmd = args.first else {
            printUsage()
            exit(0)
        }

        do {
            switch cmd {
            case "probe":
                runProbe()
            case "backup":
                try runBackup(args: Array(args.dropFirst()))
            case "show":
                try runShow(args: Array(args.dropFirst()))
            case "export-json":
                try runExportJSON(args: Array(args.dropFirst()))
            case "validate-json":
                try runValidateJSON(args: Array(args.dropFirst()))
            case "diff-json":
                try runDiffJSON(args: Array(args.dropFirst()))
            case "apply-json":
                try runApplyJSON(args: Array(args.dropFirst()))
            case "restore":
                try runRestore(args: Array(args.dropFirst()))
            case "help", "--help", "-h":
                printUsage()
            default:
                fputs("Unknown command: \(cmd)\n\n", stderr)
                printUsage()
                exit(1)
            }
        } catch {
            fputs("Error: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    static func printUsage() {
        print("""
        m908ctl — Redragon Impact M908 (04d9:fc4d) onboard memory configurator for macOS

        DISCLAIMER: Unofficial open-source tool using a reverse-engineered USB HID protocol.
        Use at your own risk. Always keep a backup before writing to your mouse.

        Commands:
          probe                                 List matching M908 HID interfaces (read-only)
          backup [output-path.json]             Save raw onboard memory backup (read-only)
          show [--profile 1..5] [--sim]         Display current onboard configuration (read-only)
          export-json [--profile 1..5] [--copy] [--sim]
                                                Export Gemini-ready JSON with _guide
          validate-json <file.json>             Validate a JSON configuration file
          diff-json <file.json> [--sim]         Show diff between current mouse and JSON file
          apply-json <file.json> [--force-no-left-click] [--yes] [--sim]
                                                Safely write JSON config with backup & verification
          restore <backup.json> [--yes]         Restore a raw memory backup file
        """)
    }

    static func makeTransport(simulated: Bool) throws -> M908Transport {
        if simulated {
            return MockM908Transport()
        }
        return try IOKitM908Transport()
    }

    static func runProbe() {
        let interfaces = IOKitM908Transport.probeAllInterfaces()
        if interfaces.isEmpty {
            print("No Redragon Impact M908 (04d9:fc4d) USB HID interfaces found.")
            return
        }
        print("Found \(interfaces.count) HID interface(s) for 04d9:fc4d:")
        for (idx, iface) in interfaces.enumerated() {
            let pairs = iface.usagePairs.map { String(format: "(0x%04X, 0x%02X)", $0.page, $0.usage) }.joined(separator: ", ")
            print("""
              [\(idx)] \(iface.productName)
                  PrimaryUsagePage: 0x\(String(iface.primaryUsagePage, radix: 16))  PrimaryUsage: 0x\(String(iface.primaryUsage, radix: 16))
                  DeviceUsagePairs: [\(pairs)]
                  MaxReportSizes:   Feature=\(iface.maxFeatureReportSize)  Input=\(iface.maxInputReportSize)  Output=\(iface.maxOutputReportSize)
                  ConfigInterface:  \(iface.isConfigInterface ? "YES (0xFFA0/0x01)" : "no")
            """)
        }
    }

    static func runBackup(args: [String]) throws {
        let sim = args.contains("--sim")
        let transport = try makeTransport(simulated: sim)
        let backup = try M908DeviceCodec.readRawBackup(from: transport)
        let manager = BackupManager()

        let customPath = args.first(where: { !$0.hasPrefix("-") })
        if let customPath {
            let url = URL(fileURLWithPath: customPath)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(backup)
            try data.write(to: url, options: .atomic)
            print("Saved raw backup to: \(url.path)")
        } else {
            let savedURL = try manager.saveBackup(backup, label: "factory")
            print("Saved raw backup to: \(savedURL.path)")
        }
    }

    static func runShow(args: [String]) throws {
        let sim = args.contains("--sim")
        let profileFilter = parseIntFlag("--profile", in: args)
        let transport = try makeTransport(simulated: sim)
        let config = try M908DeviceCodec.readConfig(from: transport)

        print("Device: \(transport.deviceInfo.productName) (VID: \(String(format: "0x%04X", transport.deviceInfo.vendorID)), PID: \(String(format: "0x%04X", transport.deviceInfo.productID)))")
        print("Active Profile: \(config.activeProfile + 1)")
        print("")

        let indices = profileFilter.map { [max(0, min(4, $0 - 1))] } ?? Array(0..<5)
        for idx in indices {
            let p = config.profiles[idx]
            print("=== Profile \(p.index + 1) \(idx == config.activeProfile ? "(ACTIVE)" : "") ===")
            print("  Polling Rate: \(p.pollingRate.rawValue) Hz")
            print("  Active DPI Stage: \(p.activeDPIStage + 1)")
            let dpiDesc = p.dpiStages.map { s in
                let label = s.xDPI == s.yDPI ? "\(s.xDPI)" : "\(s.xDPI)x\(s.yDPI)"
                return "[\(s.index + 1): \(s.enabled ? label : "off")]"
            }.joined(separator: " ")
            print("  DPI Stages: \(dpiDesc)")
            print("  LED: \(p.led.mode.displayName), Color: \(p.led.color.hexString), Brightness: \(p.led.brightness)/3, Speed: \(p.led.speed)/8")
            print("  Buttons:")
            for slot in ButtonSlot.allCases {
                print("    \(slot.jsonKey.padding(toLength: 12, withPad: " ", startingAt: 0)) -> \(p.action(for: slot).shortLabel)")
            }
            print("")
        }

        let nonEmptyMacros = config.macros.filter { !$0.events.isEmpty }
        if !nonEmptyMacros.isEmpty {
            print("=== Non-empty Macros ===")
            for m in nonEmptyMacros {
                print("  Macro \(m.index + 1): \(m.events.count) event(s)")
            }
        }
    }

    static func runExportJSON(args: [String]) throws {
        let sim = args.contains("--sim")
        let copy = args.contains("--copy")
        let profileFilter = parseIntFlag("--profile", in: args)
        let transport = try makeTransport(simulated: sim)
        let config = try M908DeviceCodec.readConfig(from: transport)
        let scope: GeminiJSONCodec.ExportScope = profileFilter.map { .singleProfile($0 - 1) } ?? .full
        let json = try GeminiJSONCodec.exportJSON(config: config, scope: scope, includeGuide: true)

        if copy {
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.setString(json, forType: .string)
            print("Copied Gemini-ready JSON to clipboard (\(json.count) characters).")
        } else {
            print(json)
        }
    }

    static func runValidateJSON(args: [String]) throws {
        guard let path = args.first(where: { !$0.hasPrefix("-") }) else {
            throw M908ValidationError.invalidJSON("Missing file path.")
        }
        let text = try String(contentsOfFile: path, encoding: .utf8)
        let parsed = try GeminiJSONCodec.importJSON(text)
        switch parsed {
        case .full(let cfg):
            let errs = SafetyValidator.validate(cfg)
            if errs.isEmpty {
                print("Valid full configuration (5 profiles, active profile \(cfg.activeProfile + 1)).")
            } else {
                for e in errs { print("Warning: \(e.localizedDescription)") }
                exit(1)
            }
        case .singleProfile(let prof):
            print("Valid single-profile configuration (Profile \(prof.index + 1), left_click present: \(prof.hasLeftClick)).")
        }
    }

    static func runDiffJSON(args: [String]) throws {
        let sim = args.contains("--sim")
        guard let path = args.first(where: { !$0.hasPrefix("-") }) else {
            throw M908ValidationError.invalidJSON("Missing file path.")
        }
        let text = try String(contentsOfFile: path, encoding: .utf8)
        let transport = try makeTransport(simulated: sim)
        let current = try M908DeviceCodec.readConfig(from: transport)
        let proposed = try resolveProposed(text: text, base: current)
        let diffs = ConfigDiff.diff(from: current, to: proposed)
        if diffs.isEmpty {
            print("No differences.")
        } else {
            for d in diffs {
                print("[\(d.category)] \(d.description)")
            }
        }
    }

    static func runApplyJSON(args: [String]) throws {
        let sim = args.contains("--sim")
        let forceNoLeft = args.contains("--force-no-left-click")
        let yes = args.contains("--yes")
        guard let path = args.first(where: { !$0.hasPrefix("-") }) else {
            throw M908ValidationError.invalidJSON("Missing file path.")
        }
        let text = try String(contentsOfFile: path, encoding: .utf8)
        let transport = try makeTransport(simulated: sim)
        let current = try M908DeviceCodec.readConfig(from: transport)
        let proposed = try resolveProposed(text: text, base: current)
        let diffs = ConfigDiff.diff(from: current, to: proposed)

        if diffs.isEmpty {
            print("No changes to write.")
            return
        }

        print("Pending changes (\(diffs.count)):")
        for d in diffs {
            print("  [\(d.category)] \(d.description)")
        }

        if !yes {
            print("\nProceed with writing to onboard memory? [y/N]: ", terminator: "")
            guard let answer = readLine()?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
                  answer == "y" || answer == "yes" else {
                print("Aborted.")
                return
            }
        }

        try SafeWriter.write(
            config: proposed,
            to: transport,
            backupManager: BackupManager(),
            allowMissingLeftClick: forceNoLeft
        )
        print("Write complete and verified byte-for-byte via read-back.")
    }

    static func runRestore(args: [String]) throws {
        let yes = args.contains("--yes")
        guard let path = args.first(where: { !$0.hasPrefix("-") }) else {
            throw M908ValidationError.invalidJSON("Missing backup file path.")
        }
        let manager = BackupManager()
        let backup = try manager.loadBackup(at: URL(fileURLWithPath: path))
        let transport = try makeTransport(simulated: false)

        if !yes {
            print("Restore raw backup from \(backup.createdAt) (\(backup.blocks.count) memory blocks)? [y/N]: ", terminator: "")
            guard let answer = readLine()?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
                  answer == "y" || answer == "yes" else {
                print("Aborted.")
                return
            }
        }

        try M908DeviceCodec.restoreRawBackup(backup, to: transport)
        print("Backup restored.")
    }

    private static func resolveProposed(text: String, base: M908Config) throws -> M908Config {
        switch try GeminiJSONCodec.importJSON(text, baseConfig: base) {
        case .full(let cfg): return cfg
        case .singleProfile(let prof):
            var copy = base
            copy.profiles[prof.index] = prof
            return copy
        }
    }

    private static func parseIntFlag(_ flag: String, in args: [String]) -> Int? {
        guard let idx = args.firstIndex(of: flag), idx + 1 < args.count else { return nil }
        return Int(args[idx + 1])
    }
}
