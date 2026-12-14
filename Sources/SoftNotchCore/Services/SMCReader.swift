import Foundation
import IOKit

/// Direct AppleSMC reader via IOKit (no root privileges required).
public final class SMCReader: @unchecked Sendable {
    private enum Layout {
        static let size = 80
        static let keyInfo = 28
        static let result = 40
        static let data8 = 42
        static let bytes = 48
    }

    private var connection: io_connect_t = 0
    private var isOpen = false
    private let lock = NSLock()

    public init() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return }
        var conn: io_connect_t = 0
        let status = IOServiceOpen(service, mach_task_self_, 0, &conn)
        IOObjectRelease(service)
        if status == KERN_SUCCESS {
            connection = conn
            isOpen = true
        }
    }

    deinit {
        if isOpen {
            IOServiceClose(connection)
        }
    }

    /// Reads the warmest valid SoC/CPU temperature across common Apple Silicon & Intel SMC keys.
    public func readPrimaryTemperature() -> Double? {
        let keys = ["Tp09", "Tp0T", "Tp01", "Tp05", "Tp0D", "Tp0H", "TC0P", "TC0E", "TC0D"]
        var readings: [Double] = []
        for key in keys {
            if let value = temperature(forKey: key), value > 5, value < 125 {
                readings.append(value)
            }
        }
        return readings.max()
    }

    public func temperature(forKey key: String) -> Double? {
        lock.lock()
        defer { lock.unlock() }
        guard isOpen else { return nil }

        let code = Self.fourCC(key)
        var infoRequest = [UInt8](repeating: 0, count: Layout.size)
        infoRequest[0] = UInt8(code & 0xFF)
        infoRequest[1] = UInt8((code >> 8) & 0xFF)
        infoRequest[2] = UInt8((code >> 16) & 0xFF)
        infoRequest[3] = UInt8((code >> 24) & 0xFF)
        infoRequest[Layout.data8] = 5

        var size: UInt32 = 4
        if let infoReply = call(infoRequest), infoReply[Layout.result] == 0 {
            let detectedSize = Self.readUInt32(infoReply, offset: Layout.keyInfo)
            if detectedSize > 0 && detectedSize <= 32 {
                size = detectedSize
            }
        }

        var readRequest = [UInt8](repeating: 0, count: Layout.size)
        readRequest[0] = infoRequest[0]
        readRequest[1] = infoRequest[1]
        readRequest[2] = infoRequest[2]
        readRequest[3] = infoRequest[3]
        readRequest[Layout.keyInfo] = UInt8(size & 0xFF)
        readRequest[Layout.keyInfo + 1] = UInt8((size >> 8) & 0xFF)
        readRequest[Layout.keyInfo + 2] = UInt8((size >> 16) & 0xFF)
        readRequest[Layout.keyInfo + 3] = UInt8((size >> 24) & 0xFF)
        readRequest[Layout.data8] = 5

        guard let reply = call(readRequest), reply[Layout.result] == 0 else { return nil }
        let raw = Array(reply[Layout.bytes..<(Layout.bytes + Int(size))])

        if size == 4 {
            let bits = UInt32(raw[0]) | (UInt32(raw[1]) << 8) | (UInt32(raw[2]) << 16) | (UInt32(raw[3]) << 24)
            return Double(Float(bitPattern: bits))
        } else if size == 2 {
            let value = (UInt16(raw[0]) << 8) | UInt16(raw[1])
            return Double(value) / 256.0
        } else if size == 1 {
            return Double(raw[0])
        }
        return nil
    }

    private func call(_ input: [UInt8]) -> [UInt8]? {
        let count = Layout.size
        let inPtr = UnsafeMutablePointer<UInt8>.allocate(capacity: count)
        let outPtr = UnsafeMutablePointer<UInt8>.allocate(capacity: count)
        defer {
            inPtr.deallocate()
            outPtr.deallocate()
        }
        inPtr.initialize(repeating: 0, count: count)
        outPtr.initialize(repeating: 0, count: count)
        for i in 0..<min(count, input.count) {
            inPtr[i] = input[i]
        }
        var outSize = count
        let status = IOConnectCallStructMethod(connection, 2, inPtr, count, outPtr, &outSize)
        guard status == KERN_SUCCESS else { return nil }
        return Array(UnsafeBufferPointer(start: outPtr, count: count))
    }

    private static func fourCC(_ s: String) -> UInt32 {
        var result: UInt32 = 0
        for b in s.utf8.prefix(4) {
            result = (result << 8) | UInt32(b)
        }
        return result
    }

    private static func readUInt32(_ bytes: [UInt8], offset: Int) -> UInt32 {
        UInt32(bytes[offset])
            | (UInt32(bytes[offset + 1]) << 8)
            | (UInt32(bytes[offset + 2]) << 16)
            | (UInt32(bytes[offset + 3]) << 24)
    }
}
