import Foundation
import Testing
@testable import IslandCompanion

@Suite struct TasbeehTests {
    private func counted(_ taps: Int, _ start: Tasbeeh = Tasbeeh(), on day: String = "d1") -> Tasbeeh {
        var tasbeeh = start
        for _ in 0..<taps { _ = tasbeeh.count(on: day) }
        return tasbeeh
    }

    private func single(_ goal: Goal) -> Tasbeeh {
        var tasbeeh = Tasbeeh()
        tasbeeh.move(by: 1)
        tasbeeh.goal = goal
        return tasbeeh
    }

    @Test(arguments: [(0, Phrase.subhanAllah, 0), (32, .subhanAllah, 32), (33, .alhamdulillah, 0), (66, .allahuAkbar, 0), (98, .allahuAkbar, 32), (99, .tahlil, 99), (100, .tahlil, 100), (101, .subhanAllah, 1)])
    func afterPrayerMovesThroughThePhrases(taps: Int, phrase: Phrase, count: Int) {
        let progress = counted(taps).progress
        #expect(progress.phrase == phrase)
        #expect(progress.count == count)
    }

    @Test func aFinishedRoundStaysFullUntilTheNextTap() {
        #expect(counted(33, single(.thirtyThree)).progress.count == 33)
        let next = counted(34, single(.thirtyThree)).progress
        #expect(next.count == 1 && next.completedRounds == 1)
    }

    @Test func countsPastAHundredWithoutAGoal() {
        #expect(counted(250, single(.open)).progress.count == 250)
    }

    @Test func undoCrossesBackIntoThePreviousPhraseAndNeverGoesNegative() {
        var tasbeeh = counted(33)
        tasbeeh.undo(on: "d1")
        #expect(tasbeeh.progress.phrase == .subhanAllah && tasbeeh.progress.count == 32)
        #expect(tasbeeh.total(on: "d1") == 32)
        var empty = Tasbeeh()
        empty.undo(on: "d1")
        #expect(empty.currentTaps == 0 && empty.total(on: "d1") == 0)
    }

    @Test func switchingAwayAndBackKeepsTheCount() {
        var tasbeeh = counted(20)
        tasbeeh.move(by: -1)
        #expect(tasbeeh.currentTaps == 0)
        tasbeeh.move(by: 1)
        #expect(tasbeeh.currentTaps == 20)
    }

    @Test func todaysTotalRestartsOnANewDay() {
        let tasbeeh = counted(5)
        #expect(tasbeeh.total(on: "d2") == 0)
        #expect(counted(1, tasbeeh, on: "d2").total(on: "d2") == 1)
    }

    @MainActor @Test func countsSurviveARelaunch() throws {
        let suite = "test-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = TasbeehStore(defaults: defaults)
        store.count()
        store.count()
        #expect(TasbeehStore(defaults: defaults).tasbeeh == store.tasbeeh)
        #expect(TasbeehStore(defaults: defaults).todayTotal == 2)
    }
}
