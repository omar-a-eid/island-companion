import AppKit
import Observation

@MainActor @Observable
final class TimerStore {
    private static let key = "countdown"
    /// A countdown that ended longer ago than this, while the Mac slept or the app was closed, ends quietly.
    private static let tooLate: TimeInterval = 5 * 60

    private(set) var current: Countdown? { didSet { save(); wait() } }
    @ObservationIgnored var show: ((Notice) -> Void)?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private(set) var waiting: Task<Void, Never>?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        current = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(Countdown.self, from: $0) }
    }

    /// Property observers don't run in `init`, so a restored countdown starts waiting here.
    func start(show: @escaping (Notice) -> Void) {
        self.show = show
        wait()
    }

    func begin(_ countdown: Countdown) { current = countdown }
    func togglePause() { current?.togglePause(at: .now) }
    func extend(by minutes: Double) { current?.extend(by: minutes, at: .now) }
    func stop() { current = nil }

    /// Ends the countdown if its time has come. A focus session leads into its break.
    func finishIfDue(at now: Date) {
        guard let ended = current, !ended.isPaused else { return }
        // The Mac's clock can be corrected during the wait, which then ends too early.
        guard ended.end <= now else { return wait() }
        let isNews = now.timeIntervalSince(ended.end) < Self.tooLate
        current = ended.kind == .focus && isNews
            ? Countdown(.rest, minutes: Countdown.breakMinutes(after: ended.length), title: ended.title, taskID: ended.taskID, now: now) : nil
        if isNews { show?(ended.finishedNotice) }
    }

    private func wait() {
        waiting?.cancel()
        guard let current, !current.isPaused, show != nil else { return }
        waiting = Task { [weak self] in
            // The continuous clock keeps counting while the Mac sleeps.
            try? await Task.pause(for: .seconds(max(current.end.timeIntervalSinceNow, 0)), tolerance: .milliseconds(100))
            guard !Task.isCancelled else { return }
            self?.finishIfDue(at: .now)
        }
    }

    private func save() { defaults.set(current.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.key) }
}

extension Countdown {
    var name: String {
        if !title.isEmpty, kind != .rest { return title }
        return switch kind {
        case .timer: String(localized: "Timer")
        case .focus: String(localized: "Focus")
        case .rest: String(localized: "Break")
        }
    }

    var symbol: String {
        switch kind {
        case .timer: "timer"
        case .focus: "scope"
        case .rest: "cup.and.saucer"
        }
    }

    var finishedNotice: Notice {
        let (title, detail) = switch kind {
        case .timer: (String(localized: "Time's up"), self.title)
        case .focus: (String(localized: "Focus finished"), String(localized: "Take a break"))
        case .rest: (String(localized: "Break finished"), String(localized: "Ready to go on?"))
        }
        return Notice(kind: .timer, level: .normal, title: title, value: end.clock(in: .current), detail: detail, customSymbol: symbol, sound: "Glass")
    }
}
