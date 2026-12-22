import Darwin
import Foundation
import IOKit.ps

actor DeviceSampler {
    private var ticks: CPUTicks?
    private var network: NetworkBytes?
    private var processes = ProcessMeter()
    private let thermometer = Thermometer()

    func read() -> DeviceReading {
        var reading = DeviceReading()
        let newTicks = Self.cpuTicks()
        if let newTicks, let ticks { reading.cpu = newTicks.usage(since: ticks) }
        ticks = newTicks

        let newNetwork = Self.networkBytes()
        if let newNetwork, let network, let rates = newNetwork.rates(since: network) {
            (reading.download, reading.upload) = rates
        }
        network = newNetwork

        reading.memoryTotal = ProcessInfo.processInfo.physicalMemory
        reading.memoryUsed = Self.memoryUsed() ?? 0
        reading.memoryPressure = Self.memoryPressure()
        reading.celsius = thermometer.celsius()
        let thermalState = ProcessInfo.processInfo.thermalState
        reading.heat = .heat(celsius: reading.celsius, system: thermalState)
        reading.isSlowedByHeat = thermalState == .serious || thermalState == .critical
        (reading.busiest, reading.largest) = processes.measure()
        let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]
        if let disk = try? URL(filePath: NSHomeDirectory()).resourceValues(forKeys: keys), let total = disk.volumeTotalCapacity, total > 0 {
            (reading.diskTotal, reading.diskFree) = (Int64(total), disk.volumeAvailableCapacityForImportantUsage ?? 0)
        }
        reading.battery = Self.battery()
        return reading
    }

    private static func cpuTicks() -> CPUTicks? {
        var info = host_cpu_load_info()
        guard hostStatistics(HOST_CPU_LOAD_INFO, &info) else { return nil }
        let (user, system, idle, nice) = info.cpu_ticks
        return CPUTicks(busy: user &+ system &+ nice, idle: idle)
    }

    /// App memory, wired and compressed: the figure Activity Monitor calls "Memory Used".
    private static func memoryUsed() -> UInt64? {
        var info = vm_statistics64()
        guard hostStatistics(HOST_VM_INFO64, &info) else { return nil }
        let app = UInt64(info.internal_page_count) - min(UInt64(info.purgeable_count), UInt64(info.internal_page_count))
        return (app + UInt64(info.wire_count) + UInt64(info.compressor_page_count)) * UInt64(sysconf(_SC_PAGESIZE))
    }

    private static func hostStatistics<Info>(_ flavor: Int32, _ info: inout Info) -> Bool {
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let words = MemoryLayout<Info>.size / MemoryLayout<integer_t>.size
        var count = mach_msg_type_number_t(words)
        return withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: words) { host_statistics64(host, flavor, $0, &count) }
        } == KERN_SUCCESS
    }

    private static func memoryPressure() -> Level {
        var level: Int32 = 1
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 else { return .normal }
        return level >= 4 ? .critical : level >= 2 ? .raised : .normal
    }

    private static func networkBytes() -> NetworkBytes? {
        var name = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var length = 0
        guard sysctl(&name, 6, nil, &length, nil, 0) == 0 else { return nil }
        var buffer = [UInt8](repeating: 0, count: length)
        guard sysctl(&name, 6, &buffer, &length, nil, 0) == 0 else { return nil }
        var total = NetworkBytes(received: 0, sent: 0, at: .now)
        buffer.withUnsafeBytes { bytes in
            var offset = 0
            while offset + MemoryLayout<if_msghdr>.size <= length {
                let header = bytes.loadUnaligned(fromByteOffset: offset, as: if_msghdr.self)
                guard header.ifm_msglen > 0 else { return }
                if Int32(header.ifm_type) == RTM_IFINFO2, offset + MemoryLayout<if_msghdr2>.size <= length {
                    let interface = bytes.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                    // Physical links only: a VPN's traffic also passes through one of these.
                    if Int32(interface.ifm_data.ifi_type) == IFT_ETHER {
                        total.received += interface.ifm_data.ifi_ibytes
                        total.sent += interface.ifm_data.ifi_obytes
                    }
                }
                offset += Int(header.ifm_msglen)
            }
        }
        return total
    }

    static func battery() -> DeviceReading.Battery? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in sources {
            guard let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  details[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let current = details[kIOPSCurrentCapacityKey] as? Int, let maximum = details[kIOPSMaxCapacityKey] as? Int, maximum > 0 else { continue }
            return .init(
                charge: Double(current) / Double(maximum), isCharging: details[kIOPSIsChargingKey] as? Bool ?? false,
                isPluggedIn: details[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue)
        }
        return nil
    }
}
