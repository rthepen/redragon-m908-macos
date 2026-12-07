import Foundation

/// High-level reader/writer that translates between `M908Config` / `RawMemoryBackup` and `M908Transport`.
public enum M908DeviceCodec {
    /// Reads the entire M908 configuration (read-only) from the device.
    public static func readConfig(from transport: M908Transport) throws -> M908Config {
        let activeProfBytes = try transport.readMemory(address: M908MemoryMap.activeProfileAddress, length: 2)
        let activeProfile = max(0, min(4, Int(activeProfBytes[0])))

        var profiles: [M908Profile] = []
        for p in 0..<M908MemoryMap.profileCount {
            let scrollBytes = try transport.readMemory(address: M908MemoryMap.scrollLinesAddress(profile: p), length: 2)
            let scrollLines = max(1, scrollBytes[0])

            let pollBytes = try transport.readMemory(address: M908MemoryMap.pollingRateAddress(profile: p), length: 2)
            let pollingRate = PollingRate(firmwareByte: pollBytes[0]) ?? .hz500

            let activeDPIBytes = try transport.readMemory(address: M908MemoryMap.activeDPIAddress(profile: p), length: 1)
            let activeDPIStage = max(0, min(4, Int(activeDPIBytes[0])))

            var stages: [DPIStage] = []
            for i in 0..<M908MemoryMap.dpiStageCount {
                let b = try transport.readMemory(address: M908MemoryMap.dpiStageAddress(profile: p, stage: i), length: 5)
                let enabled = b[0] != 0x00
                let xDPI = DPITable.decode(code: b[1], flag: b[2]) ?? 1000
                let yDPI = DPITable.decode(code: b[3], flag: b[4]) ?? xDPI
                stages.append(DPIStage(index: i, enabled: enabled, xDPI: xDPI, yDPI: yDPI))
            }

            var buttons: [ButtonAction] = []
            for slot in 0..<M908MemoryMap.buttonCount {
                let b = try transport.readMemory(address: M908MemoryMap.buttonAddress(profile: p, logicalSlot: slot), length: 4)
                buttons.append(ButtonAction.decode(b))
            }

            let ledBytes = try transport.readMemory(address: M908MemoryMap.ledAddress(profile: p), length: 7)
            let (mode, speed) = LEDMode.decode(mode: ledBytes[3], speedByte: ledBytes[4], sub: ledBytes[5])
            let brightness = max(1, min(3, Int(ledBytes[6])))
            let led = LEDSettings(
                mode: mode,
                color: RGBColor(r: ledBytes[0], g: ledBytes[1], b: ledBytes[2]),
                brightness: brightness,
                speed: speed
            )

            profiles.append(M908Profile(
                index: p,
                activeDPIStage: activeDPIStage,
                dpiStages: stages,
                pollingRate: pollingRate,
                scrollLines: scrollLines,
                led: led,
                buttons: buttons
            ))
        }

        var macros: [M908Macro] = []
        for m in 0..<M908MemoryMap.macroCount {
            let bytes = try transport.readMemory(
                address: M908MemoryMap.macroAddress(index: m),
                length: M908MemoryMap.macroSlotBytes
            )
            macros.append(M908Macro.decodeSlotBytes(index: m, bytes))
        }

        return M908Config(activeProfile: activeProfile, profiles: profiles, macros: macros)
    }

    /// Reads a raw memory snapshot of all M908 configuration regions (read-only).
    public static func readRawBackup(from transport: M908Transport) throws -> RawMemoryBackup {
        var blocks: [String: String] = [:]

        func capture(address: UInt16, length: Int) throws {
            let bytes = try transport.readMemory(address: address, length: length)
            let key = String(format: "0x%04X", address)
            blocks[key] = bytes.map { String(format: "%02X", $0) }.joined()
        }

        // Global header & settings
        try capture(address: 0x0020, length: 10) // scroll lines (5 profiles * 2)
        try capture(address: 0x002C, length: 2)  // active profile
        try capture(address: 0x0032, length: 10) // polling rates (5 profiles * 2)
        try capture(address: 0x003E, length: 2)  // header 00 00

        // Profile blocks
        for p in 0..<M908MemoryMap.profileCount {
            try capture(address: M908MemoryMap.activeDPIAddress(profile: p), length: 1)
            for i in 0..<M908MemoryMap.dpiStageCount {
                try capture(address: M908MemoryMap.dpiStageAddress(profile: p, stage: i), length: 5)
            }
            for slot in 0..<M908MemoryMap.buttonCount {
                try capture(address: M908MemoryMap.buttonAddress(profile: p, logicalSlot: slot), length: 4)
            }
        }

        // LED blocks
        try capture(address: M908MemoryMap.ledGroupHeaderAddress, length: 2)
        for p in 0..<M908MemoryMap.profileCount {
            try capture(address: M908MemoryMap.ledAddress(profile: p), length: 7)
        }

        // Macro slots
        for m in 0..<M908MemoryMap.macroCount {
            try capture(address: M908MemoryMap.macroAddress(index: m), length: M908MemoryMap.macroSlotBytes)
        }

        return RawMemoryBackup(
            deviceName: transport.deviceInfo.productName,
            vendorID: transport.deviceInfo.vendorID,
            productID: transport.deviceInfo.productID,
            blocks: blocks
        )
    }

    /// Writes a raw memory backup back to the device inside an F5 session.
    public static func restoreRawBackup(_ backup: RawMemoryBackup, to transport: M908Transport) throws {
        try transport.openSession()
        do {
            let sortedKeys = backup.blocks.keys.sorted()
            for key in sortedKeys {
                guard let hexAddr = key.hasPrefix("0x") ? String(key.dropFirst(2)) : key as String?,
                      let addr = UInt16(hexAddr, radix: 16),
                      let hexData = backup.blocks[key],
                      let bytes = decodeHex(hexData) else {
                    continue
                }
                try transport.writeMemory(address: addr, data: bytes)
            }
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
    }

    private static func decodeHex(_ hex: String) -> [UInt8]? {
        let chars = Array(hex)
        guard chars.count % 2 == 0 else { return nil }
        var bytes: [UInt8] = []
        bytes.reserveCapacity(chars.count / 2)
        for i in stride(from: 0, to: chars.count, by: 2) {
            let pair = String(chars[i..<(i + 2)])
            guard let b = UInt8(pair, radix: 16) else { return nil }
            bytes.append(b)
        }
        return bytes
    }
}
