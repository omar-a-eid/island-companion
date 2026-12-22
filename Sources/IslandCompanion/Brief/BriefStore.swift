import Foundation
import Observation

struct BriefSettings: Codable, Equatable {
    var isOn = true
    var minuteOfDay = 8 * 60
    var lastShown: Date?
}

/// Shows the day once each morning, at the chosen time or when the Mac wakes soon after it.
@MainActor @Observable
final class BriefStore {
    private static let key = "brief"
    private static let window: TimeInterval = 4 * 3600

    var settings: BriefSettings { didSet { defaults.set(try? JSONEncoder().encode(settings), forKey: Self.key) } }
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        settings = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(BriefSettings.self, from: $0) } ?? BriefSettings()
    }

    func isDue(at now: Date, calendar: Calendar = .current) -> Bool {
        guard settings.isOn, settings.lastShown.map({ !calendar.isDate($0, inSameDayAs: now) }) ?? true,
              let start = calendar.date(bySettingHour: settings.minuteOfDay / 60, minute: settings.minuteOfDay % 60, second: 0, of: now) else { return false }
        return now >= start && now < start + Self.window
    }

    func notice(at now: Date, tasks: Int, events: Int, cards: Int) -> Notice? {
        guard isDue(at: now) else { return nil }
        settings.lastShown = now
        let counts = [
            tasks > 0 ? String(localized: "\(tasks) tasks") : nil, events > 0 ? String(localized: "\(events) events") : nil,
            cards > 0 ? String(localized: "\(cards) cards") : nil,
        ].compactMap(\.self)
        return Notice(
            kind: .brief, level: .normal, title: String(localized: "Your day"), value: now.formatted(.dateTime.weekday(.abbreviated).day()),
            detail: counts.isEmpty ? String(localized: "Nothing planned") : counts.joined(separator: " · "))
    }
}

extension AgendaStore {
    /// Open tasks due by the end of today, overdue ones included.
    func tasksForToday(at now: Date) -> [TaskItem] {
        let end = Calendar.current.dateInterval(of: .day, for: now)?.end ?? now
        return openTasks(at: now).filter { ($0.due ?? .distantFuture) < end }
    }

    func eventsForToday(at now: Date) -> [EventItem] { upcoming(at: now).filter { Calendar.current.isDate($0.start, inSameDayAs: now) || $0.start < now } }
}
