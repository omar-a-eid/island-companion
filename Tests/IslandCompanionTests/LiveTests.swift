import Foundation
import Testing
@testable import IslandCompanion

@MainActor @Suite struct LiveTests {
    private let noon = Date(timeIntervalSince1970: 1_800_000_000)
    private func task(_ minutes: Double, isDone: Bool = false) -> TaskItem {
        TaskItem(id: "\(minutes)", title: "Task", due: noon + minutes * 60, isDone: isDone)
    }
    private func event(_ minutes: Double) -> EventItem {
        EventItem(id: "\(minutes)", title: "Event", start: noon + minutes * 60, end: noon + minutes * 60 + 3600)
    }

    @Test func aWorkingSessionDoesNotHideTheMusicButAWaitingOneComesFirst() {
        func sources(_ state: ClaudeSession.State) -> [LiveSource] {
            var schedule = LiveSchedule(preferences: LivePreferences())
            schedule.isMusicOn = true
            schedule.session = ClaudeSession(id: "s", folder: "api", state: state, since: .now, lastEvent: .now)
            return schedule.near(at: .now).map(\.source)
        }
        #expect(sources(.working) == [.music, .claude] && sources(.finished) == [.music, .claude])
        #expect(sources(.waiting) == [.claude, .music])
    }

    @Test func showsOnlyWhatIsNear() {
        var schedule = LiveSchedule(prayers: [PrayerMoment(prayer: .asr, date: noon + 3600)], tasks: [task(90)], events: [event(45)])
        #expect(schedule.near(at: noon).isEmpty)
        #expect(schedule.near(at: noon + 35 * 60).map(\.source) == [.prayer, .event])
        #expect(schedule.near(at: noon + 74 * 60).map(\.source) == [.prayer, .task])
        schedule.preferences.hidden = [.prayer]
        #expect(schedule.near(at: noon + 35 * 60).map(\.source) == [.event])
    }

    @Test func pointingShowsWhatComesNextWithTheNearestFirst() {
        let schedule = LiveSchedule(hasMusic: true, prayers: [PrayerMoment(prayer: .asr, date: noon + 7200)], tasks: [task(-300)], events: [event(10), event(3000)])
        #expect(schedule.all(at: noon).map(\.source) == [.event, .music, .prayer, .task])
    }

    @Test func aFinishedTaskDisappears() {
        #expect(LiveSchedule(tasks: [task(5, isDone: true)]).all(at: noon).isEmpty)
    }

    @Test func remindsOnceAndNotHoursLate() {
        let schedule = LiveSchedule(prayers: [PrayerMoment(prayer: .asr, date: noon)], tasks: [task(0), task(0.5)], events: [event(5)])
        #expect(schedule.notices(after: noon - 60, through: noon).map(\.kind) == [.prayer, .event, .task])
        #expect(schedule.notices(after: noon, through: noon + 60).map(\.kind) == [.task])
        #expect(schedule.notices(after: noon - 3600, through: noon + 3600).isEmpty)
    }

    @Test func eachReminderHasItsOwnSwitch() {
        var schedule = LiveSchedule(prayers: [PrayerMoment(prayer: .asr, date: noon)], tasks: [task(0)])
        schedule.preferences.mutedReminders = [.task]
        #expect(schedule.notices(after: noon - 60, through: noon).map(\.kind) == [.prayer])
    }

    @Test func aPrayerTimeIsHeardOnlyOnceTheSoundIsTurnedOn() {
        var schedule = LiveSchedule(prayers: [PrayerMoment(prayer: .asr, date: noon)], tasks: [task(0)])
        #expect(schedule.notices(after: noon - 60, through: noon).map(\.sound) == [nil, nil])
        schedule.preferences.playsPrayerSound = true
        #expect(schedule.notices(after: noon - 60, through: noon).map(\.sound) == [LiveSchedule.prayerSound, nil])
    }

    @Test func settingsSavedBeforeANewOptionKeepTheirChoices() throws {
        let saved = Data(#"{"hidden":["pin"],"rest":"buttons","mutedReminders":["task"],"showsDeviceWarnings":false}"#.utf8)
        let preferences = try JSONDecoder().decode(LivePreferences.self, from: saved)
        #expect(preferences == LivePreferences(rest: .buttons, hidden: [.pin], mutedReminders: [.task], showsDeviceWarnings: false, playsPrayerSound: false))
    }

    @Test func swipingGoesAroundAndNewThingsComeForward() throws {
        let defaults = try #require(UserDefaults(suiteName: "live-tests"))
        defer { defaults.removePersistentDomain(forName: "live-tests") }
        let player = PlayerStore(), agenda = AgendaStore()
        let center = LiveCenter(defaults: defaults, player: player, agenda: agenda, prayer: PrayerStore(defaults: defaults), timers: TimerStore(defaults: defaults), sessions: SessionStore(), pins: PinStore(defaults: defaults), notes: NotesStore(defaults: defaults))
        player.receive(.state(NowPlaying(title: "Song", track: "a", isPlaying: true)))
        agenda.loadSample(tasks: [TaskItem(id: "1", title: "Task", due: .now + 600)], events: [])
        func selected() -> LiveSource? { center.selected(from: center.all)?.source }
        #expect(selected() == .music)
        center.arrived([.music, .task], since: [.music])
        #expect(selected() == .task)
        center.move(by: 1)
        #expect(selected() == .music)
        #expect(center.restSide > 0)
        center.preferences.rest = .notch
        #expect(center.restSide == 0)
        center.preferences.hidden = [.music]
        #expect(selected() == .task)
        #expect(LiveCenter(defaults: defaults, player: player, agenda: agenda, prayer: PrayerStore(defaults: defaults), timers: TimerStore(defaults: defaults), sessions: SessionStore(), pins: PinStore(defaults: defaults), notes: NotesStore(defaults: defaults)).preferences == center.preferences)
    }
}
