import Foundation
import Observation
import os

@MainActor @Observable
final class SessionStore {
    /// A session that ended without saying so, such as a closed terminal, is forgotten after this.
    private static let forgottenAfter: TimeInterval = 2 * 3600
    private static let finishedStays: TimeInterval = 10 * 60
    /// Shorter work ends while the user is still looking at it.
    private static let worthMentioning: TimeInterval = 30
    private static let mostSessions = 20

    private static let logger = Logger(subsystem: "io.github.island-companion", category: "sessions")

    private(set) var sessions: [ClaudeSession] = []
    @ObservationIgnored var show: ((Notice) -> Void)?

    func receive(_ event: SessionEvent, at now: Date = .now) {
        prune(at: now)
        guard !["SessionEnd", "Interrupt"].contains(event.name) else { return sessions.removeAll { $0.id == event.session } }
        guard let state = ClaudeSession.state(after: event) else { return }
        let old = sessions.first { $0.id == event.session }
        let isSame = old?.state == state
        let session = ClaudeSession(id: event.session, folder: event.folder, state: state, since: isSame ? old?.since ?? now : now, lastEvent: now)
        sessions.removeAll { $0.id == event.session }
        sessions = Array(([session] + sessions).prefix(Self.mostSessions))
        guard !isSame else { return }
        Self.logger.info("Session is \(String(describing: state), privacy: .public)")
        if state == .waiting { show?(session.notice(at: now)) }
        if state == .finished || state == .failed, let old, now.timeIntervalSince(old.since) >= Self.worthMentioning { show?(session.notice(at: now)) }
    }

    /// The session that most needs attention: waiting, then working, then just finished.
    func foremost(at now: Date) -> ClaudeSession? {
        let live = sessions.filter { isLive($0, at: now) }
        return live.first { $0.state == .waiting } ?? live.first { $0.state == .working } ?? live.first
    }

    func prune(at now: Date) { sessions.removeAll { !isLive($0, at: now) } }

    private func isLive(_ session: ClaudeSession, at now: Date) -> Bool {
        now.timeIntervalSince(session.lastEvent) < (session.state == .finished || session.state == .failed ? Self.finishedStays : Self.forgottenAfter)
    }
}

extension ClaudeSession {
    var status: String {
        switch state {
        case .working: String(localized: "Working")
        case .waiting: String(localized: "Waiting for you")
        case .finished: String(localized: "Finished")
        case .failed: String(localized: "Stopped with an error")
        }
    }

    var symbol: String {
        switch state {
        case .working: "ellipsis"
        case .waiting: "exclamationmark.bubble"
        case .finished: "checkmark"
        case .failed: "exclamationmark.triangle"
        }
    }

    func notice(at now: Date) -> Notice {
        let title = switch state {
        case .waiting: String(localized: "Claude needs you")
        case .failed: String(localized: "Claude stopped with an error")
        case .working, .finished: String(localized: "Claude finished")
        }
        return Notice(
            kind: .claude, level: .normal, title: title,
            value: now.clock(in: .current), detail: folder)
    }
}
