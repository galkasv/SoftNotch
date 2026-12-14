import Darwin
import Foundation
import IOKit.ps

/// Samples battery percentage/remaining time for display and lightweight background
/// CPU/RAM/SMC temperature readings solely for SoftNotch system alert glows.
@MainActor
public final class SystemMetricsService: SystemMetricsProviding {
    public private(set) var snapshot = SystemMetricSnapshot()
    public var onUpdate: ((SystemMetricSnapshot) -> Void)?

    private var timer: Timer?
    private let smc = SMCReader()
    private var prevCPUInfo: processor_info_array_t?
    private var prevCPUInfoCount: mach_msg_type_number_t = 0
    private var isSampling = false

    public init() {}

    deinit {
        if let prev = prevCPUInfo {
            let size = vm_size_t(Int(prevCPUInfoCount) * MemoryLayout<integer_t>.size)
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: prev), size)
        }
    }

    public func start() {
        guard timer == nil else { return }
        tick()
        let t = Timer(timeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
        t.tolerance = 0.3
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        guard !isSampling else { return }
        isSampling = true

        let cpu = sampleCPUUsage()
        let (ramUsed, ramTotal) = sampleMemoryUsage()
        let (battery, batteryMinutes, charging) = sampleBattery()

        let smcReader = smc
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let temp = smcReader.readPrimaryTemperature()
            DispatchQueue.main.async {
                guard let self else { return }
                let next = SystemMetricSnapshot(
                    cpuPercent: cpu,
                    ramUsedGB: ramUsed,
                    ramTotalGB: ramTotal,
                    temperatureCelsius: temp,
                    batteryPercent: battery,
                    batteryTimeRemainingMinutes: batteryMinutes,
                    isCharging: charging
                )
                self.snapshot = next
                self.isSampling = false
                self.onUpdate?(next)
            }
        }
    }

    private func sampleCPUUsage() -> Double {
        var numCPUs: natural_t = 0
        var cpuInfo: processor_info_array_t?
        var numCPUInfo: mach_msg_type_number_t = 0

        let kr = host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &numCPUs, &cpuInfo, &numCPUInfo)
        guard kr == KERN_SUCCESS, let cpuInfo else { return snapshot.cpuPercent }

        defer {
            if let prev = prevCPUInfo {
                let size = vm_size_t(Int(prevCPUInfoCount) * MemoryLayout<integer_t>.size)
                vm_deallocate(mach_task_self_, vm_address_t(bitPattern: prev), size)
            }
            prevCPUInfo = cpuInfo
            prevCPUInfoCount = numCPUInfo
        }

        guard let prev = prevCPUInfo else { return 0 }

        var totalInUse: Double = 0
        var totalAll: Double = 0
        for i in 0..<Int(numCPUs) {
            let offset = Int(CPU_STATE_MAX) * i
            let user = Double(cpuInfo[offset + Int(CPU_STATE_USER)] - prev[offset + Int(CPU_STATE_USER)])
            let sys = Double(cpuInfo[offset + Int(CPU_STATE_SYSTEM)] - prev[offset + Int(CPU_STATE_SYSTEM)])
            let nice = Double(cpuInfo[offset + Int(CPU_STATE_NICE)] - prev[offset + Int(CPU_STATE_NICE)])
            let idle = Double(cpuInfo[offset + Int(CPU_STATE_IDLE)] - prev[offset + Int(CPU_STATE_IDLE)])
            let inUse = max(0, user + sys + nice)
            totalInUse += inUse
            totalAll += inUse + max(0, idle)
        }
        guard totalAll > 0 else { return 0 }
        return min(100, max(0, (totalInUse / totalAll) * 100.0))
    }

    private func sampleMemoryUsage() -> (usedGB: Double, totalGB: Double) {
        let totalBytes = Double(ProcessInfo.processInfo.physicalMemory)
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let kr = withUnsafeMutablePointer(to: &stats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard kr == KERN_SUCCESS else {
            return (0, totalBytes / 1_073_741_824.0)
        }
        let pageSize = Double(vm_kernel_page_size)
        let active = Double(stats.active_count) * pageSize
        let wired = Double(stats.wire_count) * pageSize
        let compressed = Double(stats.compressor_page_count) * pageSize
        let usedBytes = active + wired + compressed
        return (usedBytes / 1_073_741_824.0, totalBytes / 1_073_741_824.0)
    }

    private func sampleBattery() -> (percent: Int?, remainingMinutes: Int?, charging: Bool) {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else {
            return (nil, nil, false)
        }
        for ps in list {
            guard let desc = IOPSGetPowerSourceDescription(info, ps)?.takeUnretainedValue() as? [String: Any] else { continue }
            guard (desc[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType else { continue }
            let cur = desc[kIOPSCurrentCapacityKey] as? Int
            let maxCap = desc[kIOPSMaxCapacityKey] as? Int
            let pct: Int? = (cur != nil && maxCap != nil && maxCap! > 0)
                ? min(100, max(0, Int((Double(cur!) / Double(maxCap!)) * 100.0)))
                : nil
            let powerState = desc[kIOPSPowerSourceStateKey] as? String
            let isCharging = (desc[kIOPSIsChargingKey] as? Bool ?? false) || (powerState == kIOPSACPowerValue)

            let rawTime = isCharging
                ? (desc[kIOPSTimeToFullChargeKey] as? Int)
                : (desc[kIOPSTimeToEmptyKey] as? Int)
            let minutes: Int? = (rawTime != nil && rawTime! > 0 && rawTime! < 6000) ? rawTime : nil
            return (pct, minutes, isCharging)
        }
        return (nil, nil, false)
    }

    public static func formatBatteryDuration(minutes: Int?, l10n: L10n) -> String? {
        guard let minutes, minutes > 0 else { return nil }
        let h = minutes / 60
        let m = minutes % 60
        let hUnit = l10n.tr("metric.batteryHoursShort")
        let mUnit = l10n.tr("metric.batteryMinutesShort")
        if h > 0 {
            return "\(h)\(hUnit) \(m)\(mUnit)"
        }
        return "\(m)\(mUnit)"
    }
}
