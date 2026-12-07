import Foundation
import XCTest
@testable import M908Core

final class M908CoreTests: XCTestCase {
    func testDPIRoundTripAll93Entries() {
        XCTAssertEqual(DPITable.entries.count, 93)
        for entry in DPITable.entries {
            let encoded = DPITable.encode(entry.dpi)
            XCTAssertNotNil(encoded, "Missing encoding for \(entry.dpi)")
            XCTAssertEqual(encoded?.code, entry.code)
            XCTAssertEqual(encoded?.flag, entry.flag)
            let decoded = DPITable.decode(code: entry.code, flag: entry.flag)
            XCTAssertEqual(decoded, entry.dpi)
        }
        XCTAssertEqual(DPITable.snap(1550), 1500)
        XCTAssertEqual(DPITable.snap(6350), 6400)
    }

    func testButtonActionEncodeDecodeRoundTrip() {
        let samples: [ButtonAction] = [
            .leftClick,
            .rightClick,
            .middleClick,
            .back,
            .forward,
            .special(.dpiUp),
            .special(.dpiDown),
            .special(.dpiCycle),
            .special(.profileSwitch),
            .special(.ledModeSwitch),
            .key(0x04),
            .keyCombo(modifiers: [.cmd, .shift], key: 0x1D),
            .media(.playPause),
            .rapidFire(target: .leftClick, repeats: 5, delayMs: 20),
            .macro(index: 3, repeatLoop: true, count: 2),
            .disabled,
            .raw([0xAA, 0xBB, 0xCC, 0xDD]),
        ]

        for action in samples {
            let bytes = action.encode()
            XCTAssertEqual(bytes.count, 4)
            let decoded = ButtonAction.decode(bytes)
            XCTAssertEqual(decoded, action)
        }
    }

    func testLEDModeEncodeDecodeRoundTrip() {
        for mode in LEDMode.allCases {
            let speed = 6
            let enc = mode.encode(speed: speed)
            let dec = LEDMode.decode(mode: enc.mode, speedByte: enc.speed, sub: enc.sub)
            XCTAssertEqual(dec.mode, mode)
            if mode.supportsSpeed {
                XCTAssertEqual(dec.speed, speed)
            }
        }
    }

    func testMacroEncodeDecodeUpTo63Events() {
        var events: [MacroEvent] = []
        for i in 0..<21 {
            let key = UInt8(0x04 + (i % 20))
            events.append(.keyDown(key))
            events.append(.delay(ms: 20))
            events.append(.keyUp(key))
        }
        XCTAssertEqual(events.count, 63)

        let macro = M908Macro(index: 2, events: events)
        let bytes = macro.encodeSlotBytes()
        XCTAssertEqual(bytes.count, M908MemoryMap.macroSlotBytes)

        let decoded = M908Macro.decodeSlotBytes(index: 2, bytes)
        XCTAssertEqual(decoded, macro)
    }

    func testGeminiJSONExportIncludesGuideAndStripsMarkdownFences() throws {
        var config = M908Config()
        config.profiles[0].setAction(.keyCombo(modifiers: [.cmd], key: 0x06), for: .side1)
        config.profiles[0].led = LEDSettings(mode: .breathing, color: RGBColor(r: 0, g: 255, b: 128), brightness: 3, speed: 5)
        config.macros[0] = M908Macro(index: 0, events: [.keyDown(0x04), .delay(ms: 30), .keyUp(0x04)])

        let exportedFull = try GeminiJSONCodec.exportJSON(config: config, scope: .full, includeGuide: true)
        XCTAssertTrue(exportedFull.contains("\"_guide\""))
        XCTAssertTrue(exportedFull.contains("\"valid_modifiers\""))

        let fenced = """
        Here is your updated config:
        ```json
        \(exportedFull)
        ```
        """
        let imported = try GeminiJSONCodec.importJSON(fenced)
        guard case .full(let roundTripped) = imported else {
            return XCTFail("Expected full config")
        }
        XCTAssertEqual(roundTripped, config)

        let exportedSingle = try GeminiJSONCodec.exportJSON(config: config, scope: .singleProfile(0), includeGuide: true)
        let importedSingle = try GeminiJSONCodec.importJSON(exportedSingle)
        guard case .singleProfile(let prof) = importedSingle else {
            return XCTFail("Expected single profile")
        }
        XCTAssertEqual(prof, config.profiles[0])
    }

    func testSafetyValidatorRejectsMissingLeftClick() {
        var config = M908Config()
        config.profiles[1].setAction(.disabled, for: .left)
        let errors = SafetyValidator.validate(config)
        XCTAssertTrue(errors.contains(.missingLeftClick(profileNumber: 2)))

        let overridden = SafetyValidator.validate(config, allowMissingLeftClick: true)
        XCTAssertTrue(overridden.isEmpty)
    }

    func testSafeWriterWritesAndVerifiesAgainstMockTransport() throws {
        let mock = MockM908Transport()
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let backupMgr = BackupManager(directoryURL: tempDir)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        var proposed = M908Config()
        proposed.activeProfile = 2
        proposed.profiles[2].pollingRate = .hz1000
        proposed.profiles[2].setAction(.keyCombo(modifiers: [.cmd, .shift], key: 0x06), for: .side4)
        proposed.macros[1] = M908Macro(index: 1, events: [.keyDown(0x05), .delay(ms: 10), .keyUp(0x05)])

        try SafeWriter.write(config: proposed, to: mock, backupManager: backupMgr)

        let readBack = try M908DeviceCodec.readConfig(from: mock)
        XCTAssertEqual(readBack, proposed)
        XCTAssertFalse(mock.sessionOpen)
        XCTAssertEqual(mock.appliedMasks, [
            M908MemoryMap.ApplyMask.buttons,
            M908MemoryMap.ApplyMask.profile,
            M908MemoryMap.ApplyMask.dpi,
            M908MemoryMap.ApplyMask.polling,
            M908MemoryMap.ApplyMask.dpiLevel,
        ])
    }
}
