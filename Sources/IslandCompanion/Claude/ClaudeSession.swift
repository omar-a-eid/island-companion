import Foundation

/// The only parts of a Claude Code hook that leave the connector: never prompts, replies, commands or file names.
struct SessionEvent: Codable, Equatable, Sendable {
    let session: String
    let folder: String
    let name: String
    var kind: String?

    init(session: String, folder: String, name: String, kind: String? = nil) {
        (self.session, self.folder, self.name, self.kind) = (session, folder, name, kind)
    }

    init?(hookInput: Data) {
        struct Input: Decodable { let session_id: String, cwd: String?, hook_event_name: String, notification_type: String? }
        guard let input = try? JSONDecoder().decode(Input.self, from: hookInput) else { return nil }
        self.init(session: input.session_id, folder: input.cwd.map { URL(filePath: $0).lastPathComponent } ?? "", name: input.hook_event_name, kind: input.notification_type)
    }
}

struct ClaudeSession: Equatable, Identifiable {
    enum State: Equatable { case working, waiting, finished, failed }

    let id: String
    var folder: String
    var state: State
    var since: Date
    var lastEvent: Date

    /// What an event says about the session; nil when it says nothing.
    static func state(after event: SessionEvent) -> State? {
        switch event.name {
        case "UserPromptSubmit", "PostToolUse": .working
        case "Notification": ["permission_prompt", "elicitation_dialog", "elicitation_url_dialog", "agent_needs_input"].contains(event.kind) ? .waiting : nil
        case "Stop": .finished
        case "StopFailure": .failed
        default: nil
        }
    }
}
