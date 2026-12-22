import Foundation
import Testing
@testable import IslandCompanion

@MainActor @Suite struct TimerTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func withStore(_ body: (TimerStore, UserDefaults) -> Void) {
        let suite = "timer-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        body(TimerStore(defaults: defaults), defaults)
    }

    @Test func pausingKeepsTheTimeLeft() {
        var countdown = Countdown(.timer, minutes: 10, now: now)
        countdown.togglePause(at: now + 60)
        #expect(countdown.left(at: now + 5000) == 540)
        countdown.extend(by: 5, at: now + 5000)
        countdown.togglePause(at: now + 5000)
        #expect(countdown.end == now + 5000 + 840)
    }

    @Test func focusLeadsIntoABreakThenEnds() {
        withStore { store, _ in
            var notices: [Notice] = []
            store.show = { notices.append($0) }
            store.begin(Countdown(.focus, minutes: 50, title: "Report", taskID: "1", now: now))
            store.finishIfDue(at: now + 2999)
            #expect(store.current?.kind == .focus && notices.isEmpty)
            store.finishIfDue(at: now + 3000)
            #expect(store.current?.kind == .rest && store.current?.taskID == "1" && store.current?.left(at: now + 3000) == 600)
            store.finishIfDue(at: now + 3600)
            #expect(store.current == nil && notices.map(\.tab) == [.focus, .focus])
        }
    }

    @Test func aWaitThatEndsTooEarlyStartsAgain() async {
        let suite = "timer-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = TimerStore(defaults: defaults)
        store.start { _ in }
        store.begin(Countdown(.timer, minutes: 0.2 / 60, now: .now))
        store.waiting?.cancel()
        store.finishIfDue(at: .now)
        await store.waiting?.value
        #expect(store.current == nil)
    }

    @Test func survivesARestartAndEndsQuietlyWhenLongOver() {
        withStore { store, defaults in
            store.begin(Countdown(.focus, minutes: 25, now: now))
            let restored = TimerStore(defaults: defaults)
            #expect(restored.current == store.current)
            var notices: [Notice] = []
            restored.show = { notices.append($0) }
            restored.finishIfDue(at: now + 86400)
            #expect(restored.current == nil && notices.isEmpty)
        }
    }

    @Test(arguments: [("12 tea", 720, "tea"), ("١٢ شاي", 720, "شاي"), ("90", 5400, "")])
    func readsTypedTimers(text: String, seconds: Double, title: String) throws {
        let countdown = try #require(Countdown.timer(typed: text, now: now))
        #expect(countdown.left(at: now) == seconds && countdown.title == title)
    }

    @Test(arguments: ["", "0", "tea", "9999", "12tea"])
    func ignoresWhatIsNotATimer(text: String) { #expect(Countdown.timer(typed: text, now: now) == nil) }

    @Test func aRunningTimerShowsBesideTheNotch() {
        let schedule = LiveSchedule(countdown: Countdown(.timer, minutes: 90, title: "Tea", now: now))
        #expect(schedule.near(at: now).map(\.source) == [.timer])
        #expect(LiveSchedule(preferences: LivePreferences(hidden: [.timer]), countdown: schedule.countdown).near(at: now).isEmpty)
    }
}
