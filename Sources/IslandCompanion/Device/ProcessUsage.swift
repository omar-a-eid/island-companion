import AppKit
import Darwin

struct ProcessUse: Equatable, Sendable {
    let name: String
    /// Share of one processor core; can pass 1 for a program using several.
    var cores: Double
    var memory: UInt64
}

/// Measures this user's programs between two calls. Other users' processes can't be read without extra rights.
struct ProcessMeter {
    private struct Sample { let time: UInt64; let memory: UInt64 }
    private static let nanosecondsPerTick: Double = {
        var info = mach_timebase_info()
        mach_timebase_info(&info)
        return Double(info.numer) / Double(info.denom)
    }()

    private var previous: [pid_t: Sample] = [:]
    private var previousTime: UInt64 = 0

    mutating func measure() -> (busiest: ProcessUse?, largest: ProcessUse?) {
        let now = mach_absolute_time()
        let samples = Self.samples()
        defer { (previous, previousTime) = (samples, now) }

        let span = Double(now - previousTime)
        func use(_ pid: pid_t, _ sample: Sample) -> ProcessUse {
            let cores = previous[pid].map { sample.time >= $0.time ? Double(sample.time - $0.time) / span : 0 } ?? 0
            return ProcessUse(name: Self.name(pid), cores: cores, memory: sample.memory)
        }
        let busiest = previous.isEmpty ? nil : samples.max { a, b in
            a.value.time &- (previous[a.key]?.time ?? a.value.time) < b.value.time &- (previous[b.key]?.time ?? b.value.time)
        }
        let largest = samples.max { $0.value.memory < $1.value.memory }
        return (busiest.map { use($0.key, $0.value) }, largest.map { use($0.key, $0.value) })
    }

    private static func samples() -> [pid_t: Sample] {
        var pids = [pid_t](repeating: 0, count: Int(proc_listallpids(nil, 0)) + 64)
        let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        var samples: [pid_t: Sample] = [:]
        for pid in pids.prefix(Int(max(count, 0))) where pid > 0 {
            var info = rusage_info_v4()
            let result = withUnsafeMutablePointer(to: &info) { pointer in
                pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) }
            }
            if result == 0 { samples[pid] = Sample(time: info.ri_user_time + info.ri_system_time, memory: info.ri_phys_footprint) }
        }
        return samples
    }

    /// The app a program belongs to, so a helper deep inside a bundle is still recognisable.
    private static func name(_ pid: pid_t) -> String {
        var buffer = [UInt8](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        if length > 0 { return displayName(path: String(decoding: buffer.prefix(Int(length)), as: UTF8.self)) }
        // A program whose disk image was ejected has no path left, only its short name.
        let short = proc_name(pid, &buffer, UInt32(buffer.count))
        return displayName(path: String(decoding: buffer.prefix(Int(max(short, 0))), as: UTF8.self))
    }

    static func displayName(path: String) -> String {
        let parts = path.split(separator: "/")
        return parts.first { $0.hasSuffix(".app") }.map { String($0.dropLast(4)) } ?? parts.last.map(String.init) ?? "–"
    }
}
