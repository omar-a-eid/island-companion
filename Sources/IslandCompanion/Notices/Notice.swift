import SwiftUI

struct Notice: Equatable, Sendable {
    enum Kind: Hashable, Sendable, CaseIterable { case heat, processor, memory, battery, charging, prayer, task, event, timer, brief, claude, greeting, learn }

    let kind: Kind
    let level: Level
    let title: String
    let value: String
    var detail: String?

    var customSymbol: String?
    /// A system sound's name, played when the reminder comes due even if the island is open.
    var sound: String?

    /// A notice that waited longer than this is no longer news; a prayer time stays news while it is current.
    var waitingLimit: TimeInterval { kind == .prayer ? LiveSchedule.prayerStays : 10 * 60 }

    /// Two tasks due together are two notices; two heat warnings are one.
    var id: String { tab == .device ? "\(kind)" : "\(kind)-\(title)-\(detail ?? "")-\(value)" }
    var time: Duration {
        if kind == .greeting { return .seconds(5) }
        return tab == .device ? .seconds(6) : .seconds(15)
    }

    var tab: IslandTab {
        switch kind {
        case .prayer: .prayer
        case .task: .tasks
        case .event: .calendar
        case .timer: .focus
        case .brief: .brief
        case .claude: .claude
        case .greeting: .overview
        case .learn: .learn
        case .heat, .processor, .memory, .battery, .charging: .device
        }
    }

    var symbol: String {
        switch kind {
        case .heat: "thermometer.high"
        case .processor: "cpu"
        case .memory: "memorychip"
        case .battery: "battery.25percent"
        case .charging: "bolt.fill"
        case .prayer: customSymbol ?? "moon.stars"
        case .task: "checkmark.circle"
        case .event: "calendar"
        case .timer: customSymbol ?? "timer"
        case .brief: "sun.horizon"
        case .claude: "sparkles"
        case .greeting: customSymbol ?? "hand.wave.fill"
        case .learn: "lightbulb"
        }
    }
}

/// Keeps warnings rare enough to be worth reading.
struct NoticePolicy {
    /// A program must fill most of a core before mild warmth is worth mentioning.
    static let busyCores = 0.8
    private static let quietTime: TimeInterval = 15 * 60
    private static let batterySteps = [0.2, 0.1, 0.05]

    private var last: [Notice.Kind: (level: Level, at: Date)] = [:]

    /// The same warning waits before repeating, unless it got worse.
    mutating func allows(_ kind: Notice.Kind, _ level: Level, at now: Date) -> Bool {
        if let last = last[kind], level <= last.level, now.timeIntervalSince(last.at) < Self.quietTime { return false }
        last[kind] = (level, now)
        return true
    }

    /// What a thermal change deserves: heat once the chip is hot, otherwise the program behind the extra work, or nothing.
    static func warning(heat: Level, busiest: ProcessUse?) -> Notice.Kind? {
        if heat == .critical { return .heat }
        guard (busiest?.cores ?? 0) >= busyCores else { return nil }
        return heat == .raised ? .heat : .processor
    }

    static func crossedBatteryStep(from old: Double, to new: Double) -> Bool {
        batterySteps.contains { new <= $0 && old > $0 }
    }
}
