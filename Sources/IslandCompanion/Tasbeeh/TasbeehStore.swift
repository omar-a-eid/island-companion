import AppKit
import Observation
import os

@MainActor @Observable
final class TasbeehStore {
    private static let key = "tasbeeh"
    private static let logger = Logger(subsystem: "io.github.island-companion", category: "tasbeeh")

    private(set) var tasbeeh: Tasbeeh
    private(set) var completions = 0
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let now: () -> Date

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.now = now
        do {
            tasbeeh = try defaults.data(forKey: Self.key).map { try JSONDecoder().decode(Tasbeeh.self, from: $0) } ?? Tasbeeh()
        } catch {
            Self.logger.error("Saved tasbeeh could not be read: \(error)")
            tasbeeh = Tasbeeh()
        }
    }

    var todayTotal: Int { tasbeeh.total(on: today) }

    var goal: Goal {
        get { tasbeeh.goal }
        set { update { $0.goal = newValue } }
    }

    func count() {
        var outcome = Tasbeeh.Outcome.counted
        update { outcome = $0.count(on: today) }
        if outcome == .reachedGoal { completions += 1 }
        NSHapticFeedbackManager.defaultPerformer.perform(outcome == .reachedGoal ? .levelChange : .alignment, performanceTime: .now)
    }

    func undo() { update { $0.undo(on: today) } }
    func reset() { update { $0.reset() } }
    func move(by offset: Int) { update { $0.move(by: offset) } }

    private var today: String {
        now().formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
    }

    private func update(_ change: (inout Tasbeeh) -> Void) {
        change(&tasbeeh)
        do {
            defaults.set(try JSONEncoder().encode(tasbeeh), forKey: Self.key)
        } catch {
            Self.logger.error("Tasbeeh could not be saved: \(error)")
        }
    }
}
