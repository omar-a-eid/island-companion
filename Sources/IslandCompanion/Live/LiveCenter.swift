import CoreGraphics
import Foundation
import Observation

/// Knows what is worth showing beside the closed notch, and which of it is chosen.
@MainActor @Observable
final class LiveCenter {
    private static let key = "live"
    private static let minute: TimeInterval = 60
    private static let agendaRefresh = 30
    private static let iconSide: CGFloat = 44
    private static let buttonsSide: CGFloat = 72
    private static let countdownSide: CGFloat = 62

    var preferences: LivePreferences { didSet { defaults.set(try? JSONEncoder().encode(preferences), forKey: Self.key) } }
    private(set) var now = Date.now
    private var chosen: LiveSource?

    /// Asked once a minute for anything that is not tied to one moment.
    @ObservationIgnored var extraNotice: ((Date) -> Notice?)?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let player: PlayerStore
    @ObservationIgnored private let agenda: AgendaStore
    @ObservationIgnored private let prayer: PrayerStore
    @ObservationIgnored private let timers: TimerStore
    @ObservationIgnored private let sessions: SessionStore
    @ObservationIgnored private let pins: PinStore
    @ObservationIgnored private let notes: NotesStore

    init(defaults: UserDefaults, player: PlayerStore, agenda: AgendaStore, prayer: PrayerStore, timers: TimerStore, sessions: SessionStore, pins: PinStore, notes: NotesStore) {
        (self.defaults, self.player, self.agenda, self.prayer, self.timers, self.sessions, self.pins, self.notes) = (defaults, player, agenda, prayer, timers, sessions, pins, notes)
        preferences = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(LivePreferences.self, from: $0) } ?? LivePreferences()
    }

    private var schedule: LiveSchedule {
        LiveSchedule(
            preferences: preferences, countdown: timers.current, session: sessions.foremost(at: .now), isMusicOn: player.isLive, hasMusic: player.current != nil, prayers: prayer.moments(around: now),
            tasks: agenda.tasks, events: agenda.events, pins: pins.visible(tasks: agenda.tasks, notes: notes.notes, at: now))
    }

    var near: [LiveActivity] { schedule.near(at: now) }
    var all: [LiveActivity] { schedule.all(at: now) }

    /// For the open island, which also shows what the user keeps away from the notch.
    func comingUp(at now: Date) -> [LiveActivity] {
        var schedule = schedule
        schedule.preferences.hidden = []
        return schedule.all(at: now)
    }

    func selected(from activities: [LiveActivity]) -> LiveActivity? { activities.first { $0.source == chosen } ?? activities.first }

    var restSide: CGFloat {
        guard preferences.rest != .notch, let activity = selected(from: near) else { return 0 }
        if activity.source == .timer { return Self.countdownSide }
        return activity.source == .music && preferences.rest == .buttons ? Self.buttonsSide : Self.iconSide
    }

    /// One wake a minute, on the minute, also corrects itself after sleep, a new time zone or a changed clock.
    func start(show: @escaping (Notice) -> Void) {
        Task { [weak self] in
            var ticks = 0
            while !Task.isCancelled {
                let wait = Self.minute - Date.now.timeIntervalSince1970.truncatingRemainder(dividingBy: Self.minute)
                try? await Task.pause(for: .seconds(wait + 0.05), tolerance: .milliseconds(200))
                guard let self else { return }
                self.tick(to: .now, show: show)
                ticks += 1
                if ticks.isMultiple(of: Self.agendaRefresh) { await self.agenda.refresh() }
            }
        }
    }

    func tick(to date: Date, show: (Notice) -> Void) {
        let last = now
        now = date
        sessions.prune(at: date)
        schedule.notices(after: last, through: date).forEach(show)
        extraNotice?(date).map(show)
    }

    /// Something that has just become relevant comes to the front, except a Claude session: it starts all day long and has its own notice when it needs the user.
    func arrived(_ sources: [LiveSource], since old: [LiveSource]) {
        if let new = sources.last(where: { !old.contains($0) && $0 != .claude }), !old.isEmpty { chosen = new }
    }

    func move(by step: Int) {
        let all = all, current = selected(from: all)
        guard all.count > 1, let index = all.firstIndex(where: { $0.source == current?.source }) else { return }
        chosen = all[(index + step + all.count) % all.count].source
    }
}
