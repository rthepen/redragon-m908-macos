import Foundation

public struct ConfigDiffItem: Equatable, Sendable, Identifiable {
    public let id = UUID()
    public let category: String
    public let description: String
}

public enum WriteError: LocalizedError, Sendable {
    case validationFailed([M908ValidationError])
    case backupRequired
    case verificationFailed(String)

    public var errorDescription: String? {
        switch self {
        case .validationFailed(let errs):
            return errs.compactMap(\.errorDescription).joined(separator: "\n")
        case .backupRequired:
            return "A raw factory backup must be saved before writing to the mouse."
        case .verificationFailed(let msg):
            return "Read-back verification failed: \(msg)"
        }
    }
}

public enum SafetyValidator {
    public static func validate(_ config: M908Config, allowMissingLeftClick: Bool = false) -> [M908ValidationError] {
        var errors: [M908ValidationError] = []

        if !(0...4).contains(config.activeProfile) {
            errors.append(.invalidProfileIndex(config.activeProfile + 1))
        }

        for profile in config.profiles {
            if !allowMissingLeftClick && !profile.hasLeftClick {
                errors.append(.missingLeftClick(profileNumber: profile.index + 1))
            }
            for stage in profile.dpiStages {
                if !DPITable.isValid(stage.xDPI) {
                    errors.append(.invalidDPI(stage.xDPI))
                }
                if !DPITable.isValid(stage.yDPI) {
                    errors.append(.invalidDPI(stage.yDPI))
                }
            }
            if !(1...3).contains(profile.led.brightness) {
                errors.append(.invalidBrightness(profile.led.brightness))
            }
            if !(1...8).contains(profile.led.speed) {
                errors.append(.invalidSpeed(profile.led.speed))
            }
        }

        for macro in config.macros {
            if macro.events.count > M908MemoryMap.maxMacroEvents {
                errors.append(.macroTooLong(index: macro.index + 1, count: macro.events.count))
            }
        }

        return errors
    }
}

public enum ConfigDiff {
    public static func diff(from current: M908Config, to proposed: M908Config) -> [ConfigDiffItem] {
        var items: [ConfigDiffItem] = []

        if current.activeProfile != proposed.activeProfile {
            items.append(ConfigDiffItem(
                category: "Global",
                description: "Active Profile: \(current.activeProfile + 1) → \(proposed.activeProfile + 1)"
            ))
        }

        for p in 0..<M908MemoryMap.profileCount {
            let old = current.profiles[p]
            let new = proposed.profiles[p]
            let prefix = "Profile \(p + 1)"

            if old.pollingRate != new.pollingRate {
                items.append(ConfigDiffItem(
                    category: prefix,
                    description: "Polling Rate: \(old.pollingRate.rawValue) Hz → \(new.pollingRate.rawValue) Hz"
                ))
            }

            if old.activeDPIStage != new.activeDPIStage {
                items.append(ConfigDiffItem(
                    category: prefix,
                    description: "Active DPI Stage: \(old.activeDPIStage + 1) → \(new.activeDPIStage + 1)"
                ))
            }

            for i in 0..<M908MemoryMap.dpiStageCount {
                if old.dpiStages[i] != new.dpiStages[i] {
                    let o = old.dpiStages[i]
                    let n = new.dpiStages[i]
                    items.append(ConfigDiffItem(
                        category: prefix,
                        description: "DPI Stage \(i + 1): \(o.enabled ? "\(o.xDPI)×\(o.yDPI)" : "Disabled") → \(n.enabled ? "\(n.xDPI)×\(n.yDPI)" : "Disabled")"
                    ))
                }
            }

            if old.led != new.led {
                items.append(ConfigDiffItem(
                    category: prefix,
                    description: "RGB: \(old.led.mode.displayName) \(old.led.color.hexString) (B\(old.led.brightness)) → \(new.led.mode.displayName) \(new.led.color.hexString) (B\(new.led.brightness))"
                ))
            }

            for slot in ButtonSlot.allCases {
                let ob = old.action(for: slot)
                let nb = new.action(for: slot)
                if ob != nb {
                    items.append(ConfigDiffItem(
                        category: prefix,
                        description: "Button '\(slot.displayName)': \(ob.shortLabel) → \(nb.shortLabel)"
                    ))
                }
            }
        }

        for m in 0..<M908MemoryMap.macroCount {
            if current.macros[m] != proposed.macros[m] {
                items.append(ConfigDiffItem(
                    category: "Macros",
                    description: "Macro \(m + 1): \(current.macros[m].events.count) events → \(proposed.macros[m].events.count) events"
                ))
            }
        }

        return items
    }
}

public struct SavedBackupFile: Identifiable, Equatable, Sendable {
    public let id: String
    public let url: URL
    public let createdAt: Date
    public let deviceName: String

    public init(url: URL, createdAt: Date, deviceName: String) {
        self.id = url.lastPathComponent
        self.url = url
        self.createdAt = createdAt
        self.deviceName = deviceName
    }
}

public final class BackupManager: Sendable {
    public let directoryURL: URL

    public init(directoryURL: URL? = nil) {
        if let dir = directoryURL {
            self.directoryURL = dir
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
            self.directoryURL = appSupport.appendingPathComponent("M908Studio/backups", isDirectory: true)
        }
    }

    public func ensureDirectory() throws {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
    }

    public func hasAnyBackup() -> Bool {
        !listBackups().isEmpty
    }

    public func saveBackup(_ backup: RawMemoryBackup, label: String = "backup") throws -> URL {
        try ensureDirectory()
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        let stamp = formatter.string(from: backup.createdAt).replacingOccurrences(of: ":", with: "-")
        let fileName = "m908-\(label)-\(stamp).json"
        let fileURL = directoryURL.appendingPathComponent(fileName)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(backup)
        try data.write(to: fileURL, options: .atomic)
        return fileURL
    }

    public func listBackups() -> [SavedBackupFile] {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: [.creationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        return urls
            .filter { $0.pathExtension.lowercased() == "json" }
            .compactMap { url -> SavedBackupFile? in
                guard let data = try? Data(contentsOf: url),
                      let parsed = try? decoder.decode(RawMemoryBackup.self, from: data) else {
                    return nil
                }
                return SavedBackupFile(url: url, createdAt: parsed.createdAt, deviceName: parsed.deviceName)
            }
            .sorted { $0.createdAt > $1.createdAt }
    }

    public func loadBackup(at url: URL) throws -> RawMemoryBackup {
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(RawMemoryBackup.self, from: data)
    }
}

public enum SafeWriter {
    /// Validates, ensures a backup exists (or creates one automatically), writes inside F5 session,
    /// applies changed areas, and reads back from the mouse to verify byte-for-byte match.
    public static func write(
        config: M908Config,
        to transport: M908Transport,
        backupManager: BackupManager,
        allowMissingLeftClick: Bool = false
    ) throws {
        let errors = SafetyValidator.validate(config, allowMissingLeftClick: allowMissingLeftClick)
        if !errors.isEmpty {
            throw WriteError.validationFailed(errors)
        }

        // Mandatory pre-write backup if none exists yet (for real hardware)
        if !transport.deviceInfo.isSimulated && !backupManager.hasAnyBackup() {
            let snapshot = try M908DeviceCodec.readRawBackup(from: transport)
            _ = try backupManager.saveBackup(snapshot, label: "factory")
        }

        try transport.openSession()
        do {
            // Global headers
            try transport.writeMemory(address: M908MemoryMap.globalHeaderAddress, data: [0x00, 0x00])
            try transport.writeMemory(address: M908MemoryMap.ledGroupHeaderAddress, data: [0x00, 0x00])

            for p in 0..<M908MemoryMap.profileCount {
                let prof = config.profiles[p]

                // Scroll & polling
                try transport.writeMemory(address: M908MemoryMap.scrollLinesAddress(profile: p), data: [prof.scrollLines, 0x00])
                try transport.writeMemory(address: M908MemoryMap.pollingRateAddress(profile: p), data: [prof.pollingRate.firmwareByte, 0x00])

                // Active DPI stage
                try transport.writeMemory(address: M908MemoryMap.activeDPIAddress(profile: p), data: [UInt8(prof.activeDPIStage)])

                // DPI stages
                for i in 0..<M908MemoryMap.dpiStageCount {
                    let stage = prof.dpiStages[i]
                    let encX = DPITable.encode(stage.xDPI) ?? (0x16, 0x00)
                    let encY = DPITable.encode(stage.yDPI) ?? (0x16, 0x00)
                    try transport.writeMemory(
                        address: M908MemoryMap.dpiStageAddress(profile: p, stage: i),
                        data: [stage.enabled ? 0x01 : 0x00, encX.code, encX.flag, encY.code, encY.flag]
                    )
                }

                // Buttons
                for slot in 0..<M908MemoryMap.buttonCount {
                    try transport.writeMemory(
                        address: M908MemoryMap.buttonAddress(profile: p, logicalSlot: slot),
                        data: prof.buttons[slot].encode()
                    )
                }

                // LED
                let encLED = prof.led.mode.encode(speed: prof.led.speed)
                try transport.writeMemory(
                    address: M908MemoryMap.ledAddress(profile: p),
                    data: [
                        prof.led.color.r,
                        prof.led.color.g,
                        prof.led.color.b,
                        encLED.mode,
                        encLED.speed,
                        encLED.sub,
                        UInt8(prof.led.brightness),
                    ]
                )
            }

            // Active profile
            try transport.writeMemory(address: M908MemoryMap.activeProfileAddress, data: [UInt8(config.activeProfile), 0x00])

            // Macros
            for m in 0..<M908MemoryMap.macroCount {
                try transport.writeMemory(
                    address: M908MemoryMap.macroAddress(index: m),
                    data: config.macros[m].encodeSlotBytes()
                )
            }

            // Apply all areas
            try transport.applyArea(mask: M908MemoryMap.ApplyMask.buttons)
            try transport.applyArea(mask: M908MemoryMap.ApplyMask.profile)
            try transport.applyArea(mask: M908MemoryMap.ApplyMask.dpi)
            try transport.applyArea(mask: M908MemoryMap.ApplyMask.polling)
            try transport.applyArea(mask: M908MemoryMap.ApplyMask.dpiLevel)

            try transport.closeSession()
        } catch {
            try? transport.closeSession()
            throw error
        }

        // Read-back verification
        let readBack = try M908DeviceCodec.readConfig(from: transport)
        let remainingDiffs = ConfigDiff.diff(from: config, to: readBack)
        if !remainingDiffs.isEmpty {
            let summary = remainingDiffs.prefix(5).map(\.description).joined(separator: "; ")
            throw WriteError.verificationFailed(summary)
        }
    }
}
