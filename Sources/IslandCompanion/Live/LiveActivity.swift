import Foundation

/// Something the closed island can show beside the notch.
enum LiveSource: String, Codable, CaseIterable {
    case music, prayer, task, event, timer, claude, pin

    var tab: IslandTab {
        switch self {
        case .music: .nowPlaying
        case .prayer: .prayer
        case .task: .tasks
        case .event: .calendar
        case .timer: .focus
        case .claude: .claude
        case .pin: .overview
        }
    }
}

/// What stays beside the notch while nobody points at it.
enum LiveRest: String, Codable, CaseIterable { case notch, icons }

struct LivePreferences: Codable, Equatable {
    var rest = LiveRest.icons
    var hidden: Set<LiveSource> = []
    /// Sources that may show beside the notch but not interrupt when their moment comes.
    var mutedReminders: Set<LiveSource> = []
    var showsDeviceWarnings = true
    var playsPrayerSound = false
}

extension LivePreferences {
    /// Settings saved before an option existed, or with one that is gone, keep their other choices.
    init(from decoder: any Decoder) throws {
        let saved = try decoder.container(keyedBy: CodingKeys.self), standard = LivePreferences()
        self.init(
            rest: (try? saved.decodeIfPresent(LiveRest.self, forKey: .rest)) ?? standard.rest,
            hidden: try saved.decodeIfPresent(Set<LiveSource>.self, forKey: .hidden) ?? standard.hidden,
            mutedReminders: try saved.decodeIfPresent(Set<LiveSource>.self, forKey: .mutedReminders) ?? standard.mutedReminders,
            showsDeviceWarnings: try saved.decodeIfPresent(Bool.self, forKey: .showsDeviceWarnings) ?? standard.showsDeviceWarnings,
            playsPrayerSound: try saved.decodeIfPresent(Bool.self, forKey: .playsPrayerSound) ?? standard.playsPrayerSound)
    }
}

struct LiveActivity: Equatable, Identifiable {
    let source: LiveSource
    var title = ""
    var symbol = "music.note"
    var date: Date?
    var timeZone = TimeZone.current
    var joinURL: URL?
    var countdown: Countdown?
    var session: ClaudeSession?
    var pinCount = 0
    /// The task's or event's own identifier.
    var item: String?

    var id: LiveSource { source }
}

/// Decides what the closed island shows and when a reminder is due. Everything depends only on `now`.
struct LiveSchedule {
    static let prayerSound = "Hero"
    private static let lead: TimeInterval = 30 * 60
    private static let day: TimeInterval = 24 * 3600
    static let prayerStays: TimeInterval = 15 * 60
    private static let taskStays: TimeInterval = 60 * 60
    private static let eventStays: TimeInterval = 10 * 60
    private static let eventNotice: TimeInterval = 5 * 60
    /// After the Mac wakes, anything older than this has lost its point.
    private static let tooLate: TimeInterval = 5 * 60

    var preferences = LivePreferences()
    var countdown: Countdown?
    var session: ClaudeSession?
    var isMusicOn = false
    /// Also true for a song paused a while ago, which pointing at the notch can resume.
    var hasMusic = false
    var prayers: [PrayerMoment] = []
    var tasks: [TaskItem] = []
    var events: [EventItem] = []
    var pins: [Pin] = []

    /// Happening now or within half an hour, then what the user pinned.
    func near(at now: Date) -> [LiveActivity] {
        shown([
            timer, session?.state == .waiting ? claude : nil, isMusicOn ? LiveActivity(source: .music) : nil, session?.state == .waiting ? nil : claude,
            prayer(at: now, within: Self.lead), task(at: now, within: Self.lead), event(at: now, within: Self.lead), pinned,
        ])
    }

    /// Everything worth a look: what is near first, then what comes next.
    func all(at now: Date) -> [LiveActivity] {
        let near = near(at: now)
        let next = shown([hasMusic ? LiveActivity(source: .music) : nil, prayer(at: now, within: Self.day), task(at: now, within: Self.day) ?? overdue(at: now), event(at: now, within: Self.day)])
        return near + next.filter { item in !near.contains { $0.source == item.source } }
    }

    private var timer: LiveActivity? {
        countdown.map { LiveActivity(source: .timer, title: $0.name, symbol: $0.symbol, countdown: $0) }
    }

    private var pinned: LiveActivity? {
        pins.first.map { LiveActivity(source: .pin, title: $0.title, symbol: "pin.fill", pinCount: pins.count) }
    }

    private var claude: LiveActivity? {
        session.map { LiveActivity(source: .claude, title: $0.folder, symbol: "sparkles", session: $0) }
    }

    private func shown(_ activities: [LiveActivity?]) -> [LiveActivity] {
        activities.compactMap(\.self).filter { !preferences.hidden.contains($0.source) }
    }

    private func prayer(at now: Date, within limit: TimeInterval) -> LiveActivity? {
        prayers.first { $0.date.addingTimeInterval(Self.prayerStays) > now && $0.date.timeIntervalSince(now) <= limit }.map {
            LiveActivity(source: .prayer, title: $0.prayer.name, symbol: $0.prayer.symbol, date: $0.date, timeZone: $0.timeZone)
        }
    }

    private var datedTasks: [TaskItem] {
        tasks.filter { !$0.isDone && !$0.isAllDay && $0.due != nil }.sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
    }

    private func task(at now: Date, within limit: TimeInterval) -> LiveActivity? {
        datedTasks.first {
            let wait = ($0.due ?? .distantFuture).timeIntervalSince(now)
            return wait > -Self.taskStays && wait <= limit
        }.map(Self.activity)
    }

    private func overdue(at now: Date) -> LiveActivity? { datedTasks.last { $0.isOverdue(at: now) }.map(Self.activity) }

    private func event(at now: Date, within limit: TimeInterval) -> LiveActivity? {
        events.first {
            !$0.isAllDay && $0.end > now && $0.start.addingTimeInterval(Self.eventStays) > now && $0.start.timeIntervalSince(now) <= limit
        }.map { LiveActivity(source: .event, title: $0.title, symbol: "calendar", date: $0.start, joinURL: $0.joinURL, item: $0.id) }
    }

    private static func activity(_ task: TaskItem) -> LiveActivity {
        LiveActivity(source: .task, title: task.title, symbol: "checkmark.circle", date: task.due, item: task.id)
    }

    // MARK: Reminders

    /// Reminders whose moment fell after `last` and up to `now`.
    func notices(after last: Date, through now: Date) -> [Notice] {
        func isDue(_ date: Date) -> Bool { date > max(last, now.addingTimeInterval(-Self.tooLate)) && date <= now }
        var notices: [Notice] = []
        if !preferences.mutedReminders.contains(.prayer) {
            notices += prayers.filter { isDue($0.date) }.map {
                Notice(kind: .prayer, level: .normal, title: $0.prayer.name, value: $0.clock, detail: String(localized: "It's time to pray"), customSymbol: $0.prayer.symbol,
                       sound: preferences.playsPrayerSound ? Self.prayerSound : nil)
            }
        }
        if !preferences.mutedReminders.contains(.event) {
            notices += events.filter { !$0.isAllDay && isDue($0.start.addingTimeInterval(-Self.eventNotice)) }.map {
                Notice(kind: .event, level: .normal, title: String(localized: "Starting soon"), value: $0.start.clock(in: .current), detail: $0.title)
            }
        }
        if !preferences.mutedReminders.contains(.task) {
            notices += tasks.filter { !$0.isDone && !$0.isAllDay && isDue($0.due ?? .distantPast) }.map {
                Notice(kind: .task, level: .normal, title: String(localized: "Task due"), value: ($0.due ?? now).clock(in: .current), detail: $0.title)
            }
        }
        return notices
    }
}
