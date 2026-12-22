import Foundation

struct Countdown: Codable, Equatable {
    enum Kind: String, Codable { case timer, focus, rest }

    let kind: Kind
    var title = ""
    var taskID: String?
    private(set) var length: TimeInterval
    private(set) var end: Date
    /// Set only while paused.
    private(set) var pausedLeft: TimeInterval?

    init(_ kind: Kind, minutes: Double, title: String = "", taskID: String? = nil, now: Date) {
        (self.kind, self.title, self.taskID, length, end) = (kind, title, taskID, minutes * 60, now + minutes * 60)
    }

    var isPaused: Bool { pausedLeft != nil }
    func left(at now: Date) -> TimeInterval { max(pausedLeft ?? end.timeIntervalSince(now), 0) }
    func progress(at now: Date) -> Double { length > 0 ? 1 - min(left(at: now) / length, 1) : 1 }

    mutating func togglePause(at now: Date) {
        if let left = pausedLeft { (end, pausedLeft) = (now + left, nil) } else { pausedLeft = left(at: now) }
    }

    mutating func extend(by minutes: Double, at now: Date) {
        length += minutes * 60
        if let left = pausedLeft { pausedLeft = left + minutes * 60 } else { end = max(end, now) + minutes * 60 }
    }

    /// A longer focus earns a longer break.
    static func breakMinutes(after focus: TimeInterval) -> Double { focus >= 45 * 60 ? 10 : 5 }

    static let maximumMinutes = 24.0 * 60

    /// "12 tea" or "١٢ شاي": the minutes come first, the name is optional.
    static func timer(typed text: String, now: Date) -> Countdown? {
        guard let match = text.trimmingCharacters(in: .whitespaces).firstMatch(of: /^(\d{1,4})(?:\s+(.+))?$/),
              let minutes = Double(String(match.1.compactMap { $0.wholeNumberValue.map(String.init) }.joined())),
              minutes > 0, minutes <= maximumMinutes else { return nil }
        return Countdown(.timer, minutes: minutes, title: match.2.map(String.init) ?? "", now: now)
    }
}
