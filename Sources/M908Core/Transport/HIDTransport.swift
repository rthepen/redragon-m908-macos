import Foundation
import IOKit
import IOKit.hid

public struct M908DeviceInfo: Equatable, Sendable {
    public let productName: String
    public let vendorID: Int
    public let productID: Int
    public let locationID: Int
    public let maxFeatureReportSize: Int
    public let isSimulated: Bool

    public init(
        productName: String,
        vendorID: Int,
        productID: Int,
        locationID: Int,
        maxFeatureReportSize: Int,
        isSimulated: Bool
    ) {
        self.productName = productName
        self.vendorID = vendorID
        self.productID = productID
        self.locationID = locationID
        self.maxFeatureReportSize = maxFeatureReportSize
        self.isSimulated = isSimulated
    }
}

public struct HIDInterfaceProbe: Sendable {
    public let productName: String
    public let vendorID: Int
    public let productID: Int
    public let primaryUsagePage: Int
    public let primaryUsage: Int
    public let maxFeatureReportSize: Int
    public let maxInputReportSize: Int
    public let maxOutputReportSize: Int
    public let usagePairs: [(page: Int, usage: Int)]
    public let isConfigInterface: Bool
}

public enum TransportError: LocalizedError, Sendable {
    case deviceNotFound
    case openFailed(kernReturn: Int32)
    case reportFailed(operation: String, kernReturn: Int32)
    case unexpectedResponse(String)
    case invalidLength(Int)

    public var errorDescription: String? {
        switch self {
        case .deviceNotFound:
            return "Redragon Impact M908 (04d9:fc4d) configuration interface (0xFFA0) not found."
        case .openFailed(let kr):
            let hex = String(UInt32(bitPattern: kr), radix: 16, uppercase: true)
            if kr == kIOReturnNotPermitted {
                return "Permission denied opening IOHIDDevice (0x\(hex)). Grant Input Monitoring to M908 Studio in System Settings → Privacy & Security → Input Monitoring."
            }
            return "Failed to open IOHIDDevice (IOReturn: 0x\(hex))."
        case .reportFailed(let op, let kr):
            let hex = String(UInt32(bitPattern: kr), radix: 16, uppercase: true)
            return "HID \(op) failed (IOReturn: 0x\(hex))."
        case .unexpectedResponse(let msg):
            return "Unexpected HID response: \(msg)"
        case .invalidLength(let len):
            return "Invalid read/write length: \(len)"
        }
    }
}

/// Abstract transport for reading/writing M908 onboard memory.
public protocol M908Transport: Sendable {
    var deviceInfo: M908DeviceInfo { get }
    func readMemory(address: UInt16, length: Int) throws -> [UInt8]
    func writeMemory(address: UInt16, data: [UInt8]) throws
    func openSession() throws
    func closeSession() throws
    func applyArea(mask: UInt8) throws
}

/// Real hardware transport using Apple IOKit (`IOHIDManager` / `IOHIDDeviceGetReport` / `IOHIDDeviceSetReport`).
public final class IOKitM908Transport: M908Transport, @unchecked Sendable {
    private let manager: IOHIDManager
    private let device: IOHIDDevice
    public let deviceInfo: M908DeviceInfo

    public static func probeAllInterfaces() -> [HIDInterfaceProbe] {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let match: [String: Any] = [
            kIOHIDVendorIDKey as String: M908MemoryMap.vendorID,
            kIOHIDProductIDKey as String: M908MemoryMap.productID,
        ]
        IOHIDManagerSetDeviceMatching(manager, match as CFDictionary)
        IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        defer { IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone)) }

        guard let cfSet = IOHIDManagerCopyDevices(manager) else { return [] }
        let devices = (cfSet as NSSet).allObjects as? [IOHIDDevice] ?? []

        return devices.map { dev in
            let name = Self.stringProp(dev, kIOHIDProductKey) ?? "USB Gaming Mouse"
            let vid = Self.intProp(dev, kIOHIDVendorIDKey) ?? 0
            let pid = Self.intProp(dev, kIOHIDProductIDKey) ?? 0
            let usagePage = Self.intProp(dev, kIOHIDPrimaryUsagePageKey) ?? 0
            let usage = Self.intProp(dev, kIOHIDPrimaryUsageKey) ?? 0
            let maxFeature = Self.intProp(dev, kIOHIDMaxFeatureReportSizeKey) ?? 0
            let maxInput = Self.intProp(dev, kIOHIDMaxInputReportSizeKey) ?? 0
            let maxOutput = Self.intProp(dev, kIOHIDMaxOutputReportSizeKey) ?? 0
            let pairs = Self.usagePairs(dev)
            let isConfig = pairs.contains { $0.page == M908MemoryMap.configUsagePage && $0.usage == M908MemoryMap.configUsage }
            return HIDInterfaceProbe(
                productName: name,
                vendorID: vid,
                productID: pid,
                primaryUsagePage: usagePage,
                primaryUsage: usage,
                maxFeatureReportSize: maxFeature,
                maxInputReportSize: maxInput,
                maxOutputReportSize: maxOutput,
                usagePairs: pairs,
                isConfigInterface: isConfig
            )
        }
    }

    public init() throws {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let match: [String: Any] = [
            kIOHIDVendorIDKey as String: M908MemoryMap.vendorID,
            kIOHIDProductIDKey as String: M908MemoryMap.productID,
        ]
        IOHIDManagerSetDeviceMatching(manager, match as CFDictionary)
        let mgrOpen = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        guard mgrOpen == kIOReturnSuccess else {
            throw TransportError.openFailed(kernReturn: mgrOpen)
        }

        guard let cfSet = IOHIDManagerCopyDevices(manager),
              let devices = (cfSet as NSSet).allObjects as? [IOHIDDevice] else {
            IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
            throw TransportError.deviceNotFound
        }

        // CRITICAL: On macOS, PrimaryUsagePage on Interface 2 is 12 (Consumer),
        // while DeviceUsagePairs contains BOTH (12, 1) and (0xFFA0 / 65440, 1).
        guard let configDev = devices.first(where: { dev in
            let pairs = Self.usagePairs(dev)
            return pairs.contains { $0.page == M908MemoryMap.configUsagePage && $0.usage == M908MemoryMap.configUsage }
        }) else {
            IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
            throw TransportError.deviceNotFound
        }

        let devOpen = IOHIDDeviceOpen(configDev, IOOptionBits(kIOHIDOptionsTypeNone))
        guard devOpen == kIOReturnSuccess else {
            IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
            throw TransportError.openFailed(kernReturn: devOpen)
        }

        self.manager = manager
        self.device = configDev
        self.deviceInfo = M908DeviceInfo(
            productName: Self.stringProp(configDev, kIOHIDProductKey) ?? "Redragon Impact M908",
            vendorID: Self.intProp(configDev, kIOHIDVendorIDKey) ?? M908MemoryMap.vendorID,
            productID: Self.intProp(configDev, kIOHIDProductIDKey) ?? M908MemoryMap.productID,
            locationID: Self.intProp(configDev, kIOHIDLocationIDKey) ?? 0,
            maxFeatureReportSize: Self.intProp(configDev, kIOHIDMaxFeatureReportSizeKey) ?? 0,
            isSimulated: false
        )
    }

    deinit {
        IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
    }

    public func readMemory(address: UInt16, length: Int) throws -> [UInt8] {
        guard length > 0 else { return [] }

        // Choose appropriate report ID & size
        let (rid, reportSize): (UInt8, Int)
        if length <= 8 {
            (rid, reportSize) = (M908MemoryMap.Report.smallID, M908MemoryMap.Report.smallSize)
        } else if length <= 56 {
            (rid, reportSize) = (M908MemoryMap.Report.mediumID, M908MemoryMap.Report.mediumSize)
        } else if length <= 248 {
            (rid, reportSize) = (M908MemoryMap.Report.macroID, M908MemoryMap.Report.macroSize)
        } else {
            throw TransportError.invalidLength(length)
        }

        var request = [UInt8](repeating: 0, count: reportSize)
        request[0] = rid
        request[1] = M908MemoryMap.Command.read
        request[2] = UInt8(address & 0xFF)
        request[3] = UInt8((address >> 8) & 0xFF)
        request[4] = UInt8(length)

        let setRes = setFeatureReport(reportID: rid, data: request)
        guard setRes == kIOReturnSuccess else {
            throw TransportError.reportFailed(operation: "SetReport(F2)", kernReturn: setRes)
        }

        // Brief settle delay for Holtek MCU
        usleep(2000)

        var response = [UInt8](repeating: 0, count: reportSize)
        var outLen = CFIndex(reportSize)
        let getRes = response.withUnsafeMutableBufferPointer { buf in
            IOHIDDeviceGetReport(
                device,
                kIOHIDReportTypeFeature,
                CFIndex(rid),
                buf.baseAddress!,
                &outLen
            )
        }
        guard getRes == kIOReturnSuccess else {
            throw TransportError.reportFailed(operation: "GetReport(F2)", kernReturn: getRes)
        }
        guard outLen >= 8 + length else {
            throw TransportError.unexpectedResponse("Short report \(outLen) bytes (expected >= \(8 + length))")
        }

        return Array(response[8..<(8 + length)])
    }

    public func writeMemory(address: UInt16, data: [UInt8]) throws {
        guard !data.isEmpty else { return }
        let (rid, reportSize): (UInt8, Int)
        if data.count <= 8 {
            (rid, reportSize) = (M908MemoryMap.Report.smallID, M908MemoryMap.Report.smallSize)
        } else if data.count <= 56 {
            (rid, reportSize) = (M908MemoryMap.Report.mediumID, M908MemoryMap.Report.mediumSize)
        } else if data.count <= 248 {
            (rid, reportSize) = (M908MemoryMap.Report.macroID, M908MemoryMap.Report.macroSize)
        } else {
            throw TransportError.invalidLength(data.count)
        }

        var packet = [UInt8](repeating: 0, count: reportSize)
        packet[0] = rid
        packet[1] = M908MemoryMap.Command.write
        packet[2] = UInt8(address & 0xFF)
        packet[3] = UInt8((address >> 8) & 0xFF)
        packet[4] = UInt8(data.count)
        for (i, b) in data.enumerated() {
            packet[8 + i] = b
        }

        let res = setFeatureReport(reportID: rid, data: packet)
        guard res == kIOReturnSuccess else {
            throw TransportError.reportFailed(operation: "SetReport(F3)", kernReturn: res)
        }
        usleep(2000)
    }

    public func openSession() throws {
        var packet = [UInt8](repeating: 0, count: M908MemoryMap.Report.smallSize)
        packet[0] = M908MemoryMap.Report.smallID
        packet[1] = M908MemoryMap.Command.session
        packet[2] = 0x00
        let res = setFeatureReport(reportID: M908MemoryMap.Report.smallID, data: packet)
        guard res == kIOReturnSuccess else {
            throw TransportError.reportFailed(operation: "SetReport(F5 00)", kernReturn: res)
        }
        usleep(2000)
    }

    public func closeSession() throws {
        var packet = [UInt8](repeating: 0, count: M908MemoryMap.Report.smallSize)
        packet[0] = M908MemoryMap.Report.smallID
        packet[1] = M908MemoryMap.Command.session
        packet[2] = 0x01
        let res = setFeatureReport(reportID: M908MemoryMap.Report.smallID, data: packet)
        guard res == kIOReturnSuccess else {
            throw TransportError.reportFailed(operation: "SetReport(F5 01)", kernReturn: res)
        }
        usleep(3000)
    }

    public func applyArea(mask: UInt8) throws {
        var packet = [UInt8](repeating: 0, count: M908MemoryMap.Report.smallSize)
        packet[0] = M908MemoryMap.Report.smallID
        packet[1] = M908MemoryMap.Command.apply
        packet[2] = 0x02
        packet[3] = mask
        let res = setFeatureReport(reportID: M908MemoryMap.Report.smallID, data: packet)
        guard res == kIOReturnSuccess else {
            throw TransportError.reportFailed(operation: "SetReport(F1 02 \(String(format: "%02X", mask)))", kernReturn: res)
        }
        usleep(2000)
    }

    private func setFeatureReport(reportID: UInt8, data: [UInt8]) -> IOReturn {
        data.withUnsafeBufferPointer { buf in
            IOHIDDeviceSetReport(
                device,
                kIOHIDReportTypeFeature,
                CFIndex(reportID),
                buf.baseAddress!,
                data.count
            )
        }
    }

    private static func intProp(_ device: IOHIDDevice, _ key: String) -> Int? {
        guard let val = IOHIDDeviceGetProperty(device, key as CFString) else { return nil }
        return (val as? NSNumber)?.intValue
    }

    private static func stringProp(_ device: IOHIDDevice, _ key: String) -> String? {
        IOHIDDeviceGetProperty(device, key as CFString) as? String
    }

    private static func usagePairs(_ device: IOHIDDevice) -> [(page: Int, usage: Int)] {
        guard let raw = IOHIDDeviceGetProperty(device, kIOHIDDeviceUsagePairsKey as CFString) as? [[String: Any]] else {
            return []
        }
        return raw.compactMap { dict in
            guard let page = (dict[kIOHIDDeviceUsagePageKey as String] as? NSNumber)?.intValue else { return nil }
            let usage = (dict[kIOHIDDeviceUsageKey as String] as? NSNumber)?.intValue ?? 0
            return (page, usage)
        }
    }
}

/// In-memory simulated M908 EEPROM for Demo mode and unit tests.
public final class MockM908Transport: M908Transport, @unchecked Sendable {
    public let deviceInfo = M908DeviceInfo(
        productName: "Redragon Impact M908 (Simulator)",
        vendorID: M908MemoryMap.vendorID,
        productID: M908MemoryMap.productID,
        locationID: 0,
        maxFeatureReportSize: 2048,
        isSimulated: true
    )

    private var memory: [UInt8]
    public private(set) var sessionOpen = false
    public private(set) var appliedMasks: [UInt8] = []

    public init(initialConfig: M908Config = M908Config()) {
        self.memory = [UInt8](repeating: 0, count: 0x1100)
        // Populate memory from initialConfig
        seed(from: initialConfig)
    }

    public func seed(from config: M908Config) {
        memory[Int(M908MemoryMap.activeProfileAddress)] = UInt8(config.activeProfile)
        memory[Int(M908MemoryMap.activeProfileAddress) + 1] = 0x00

        for p in 0..<M908MemoryMap.profileCount {
            let prof = config.profiles[p]
            let scrollAddr = Int(M908MemoryMap.scrollLinesAddress(profile: p))
            memory[scrollAddr] = prof.scrollLines
            memory[scrollAddr + 1] = 0x00

            let pollAddr = Int(M908MemoryMap.pollingRateAddress(profile: p))
            memory[pollAddr] = prof.pollingRate.firmwareByte
            memory[pollAddr + 1] = 0x00

            memory[Int(M908MemoryMap.activeDPIAddress(profile: p))] = UInt8(prof.activeDPIStage)

            for i in 0..<M908MemoryMap.dpiStageCount {
                let stage = prof.dpiStages[i]
                let addr = Int(M908MemoryMap.dpiStageAddress(profile: p, stage: i))
                let encX = DPITable.encode(stage.xDPI) ?? (0x16, 0x00)
                let encY = DPITable.encode(stage.yDPI) ?? (0x16, 0x00)
                memory[addr] = stage.enabled ? 0x01 : 0x00
                memory[addr + 1] = encX.code
                memory[addr + 2] = encX.flag
                memory[addr + 3] = encY.code
                memory[addr + 4] = encY.flag
            }

            for slot in 0..<M908MemoryMap.buttonCount {
                let addr = Int(M908MemoryMap.buttonAddress(profile: p, logicalSlot: slot))
                let bytes = prof.buttons[slot].encode()
                for j in 0..<4 { memory[addr + j] = bytes[j] }
            }

            let ledAddr = Int(M908MemoryMap.ledAddress(profile: p))
            let encLED = prof.led.mode.encode(speed: prof.led.speed)
            memory[ledAddr] = prof.led.color.r
            memory[ledAddr + 1] = prof.led.color.g
            memory[ledAddr + 2] = prof.led.color.b
            memory[ledAddr + 3] = encLED.mode
            memory[ledAddr + 4] = encLED.speed
            memory[ledAddr + 5] = encLED.sub
            memory[ledAddr + 6] = UInt8(prof.led.brightness)
        }

        for m in 0..<M908MemoryMap.macroCount {
            let addr = Int(M908MemoryMap.macroAddress(index: m))
            let bytes = config.macros[m].encodeSlotBytes()
            for j in 0..<M908MemoryMap.macroSlotBytes {
                memory[addr + j] = bytes[j]
            }
        }
    }

    public func readMemory(address: UInt16, length: Int) throws -> [UInt8] {
        let start = Int(address)
        guard start >= 0, start + length <= memory.count else {
            throw TransportError.invalidLength(length)
        }
        return Array(memory[start..<(start + length)])
    }

    public func writeMemory(address: UInt16, data: [UInt8]) throws {
        let start = Int(address)
        guard start >= 0, start + data.count <= memory.count else {
            throw TransportError.invalidLength(data.count)
        }
        for (i, b) in data.enumerated() {
            memory[start + i] = b
        }
    }

    public func openSession() throws {
        sessionOpen = true
    }

    public func closeSession() throws {
        sessionOpen = false
    }

    public func applyArea(mask: UInt8) throws {
        appliedMasks.append(mask)
    }
}
