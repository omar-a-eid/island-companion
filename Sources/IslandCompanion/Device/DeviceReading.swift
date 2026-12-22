import Foundation

enum Level: Int, Comparable, Sendable {
    case normal, raised, critical
    static func < (a: Level, b: Level) -> Bool { a.rawValue < b.rawValue }
}

struct DeviceReading: Equatable, Sendable {
    struct Battery: Equatable, Sendable { var charge: Double; var isCharging: Bool; var isPluggedIn: Bool }

    var cpu: Double?
    var memoryUsed: UInt64 = 0
    var memoryTotal: UInt64 = 1
    var memoryPressure = Level.normal
    var celsius: Double?
    var heat = Level.normal
    var isSlowedByHeat = false
    var diskFree: Int64 = 0
    var diskTotal: Int64 = 1
    var battery: Battery?
    var download: Double?
    var upload: Double?
    var busiest: ProcessUse?
    var largest: ProcessUse?

    var memory: Double { Double(memoryUsed) / Double(memoryTotal) }
    var disk: Double { 1 - Double(diskFree) / Double(diskTotal) }
    var diskLevel: Level { disk > 0.95 ? .critical : disk > 0.88 ? .raised : .normal }
    var cpuLevel: Level { (cpu ?? 0) > 0.95 ? .critical : (cpu ?? 0) > 0.8 ? .raised : .normal }
}

extension Level {
    private static let warm = 75.0
    private static let hot = 95.0

    /// The degrees decide, so one temperature always reads the same way. macOS's own rating only counts
    /// when it is slowing the Mac down, or when there is no sensor to read.
    static func heat(celsius: Double?, system: ProcessInfo.ThermalState) -> Level {
        if system == .serious || system == .critical { return .critical }
        guard let celsius else { return system == .fair ? .raised : .normal }
        return celsius >= hot ? .critical : celsius >= warm ? .raised : .normal
    }
}

struct CPUTicks: Equatable, Sendable {
    var busy: UInt32
    var idle: UInt32

    /// The kernel's counters are 32-bit and wrap around.
    func usage(since earlier: CPUTicks) -> Double? {
        let busy = Double(self.busy &- earlier.busy), idle = Double(self.idle &- earlier.idle)
        return busy + idle > 0 ? busy / (busy + idle) : nil
    }
}

struct NetworkBytes: Equatable, Sendable {
    var received: UInt64
    var sent: UInt64
    var at: Date

    /// Nil when an interface disappeared and the totals went backwards.
    func rates(since earlier: NetworkBytes) -> (download: Double, upload: Double)? {
        let seconds = at.timeIntervalSince(earlier.at)
        guard seconds > 0, received >= earlier.received, sent >= earlier.sent else { return nil }
        return (Double(received - earlier.received) / seconds, Double(sent - earlier.sent) / seconds)
    }
}
