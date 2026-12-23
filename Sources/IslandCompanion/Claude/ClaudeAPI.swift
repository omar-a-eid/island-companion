import Foundation

struct ChatMessage: Codable, Equatable, Sendable {
    enum Role: String, Codable, Sendable { case user, assistant }
    let role: Role
    var content: String
}

enum AskFailure: Error, Equatable { case badKey, noCredit, tooMany, busy, refused, tooLong, offline, other }

/// https://platform.claude.com/docs/en/build-with-claude/streaming
struct ClaudeAPI: Sendable {
    static let model = "claude-opus-5-6"
    private static let system = """
        You answer quick questions in a small panel on the user's Mac. Answer in the language of the question. \
        Be brief and direct: a few sentences of plain text, without Markdown.
        """

    private struct Body: Encodable {
        struct Output: Encodable { let effort: String }
        let model: String, max_tokens: Int, stream: Bool, system: String, fallbacks: String, output_config: Output, messages: [ChatMessage]
    }

    private static let writer = "You write short learning tips for an app that reads your reply as data. Reply with the JSON asked for and nothing else."

    static func request(_ messages: [ChatMessage], key: String, system: String = system) throws -> URLRequest {
        var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!, timeoutInterval: 120)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(key, forHTTPHeaderField: "x-api-key")
        request.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        request.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        request.httpBody = try JSONEncoder().encode(Body(
            model: model, max_tokens: 8000, stream: true, system: system, fallbacks: "default", output_config: .init(effort: "medium"), messages: messages))
        return request
    }

    /// Follows the answer line by line; returns the new text a line brought.
    struct Reader {
        private struct Event: Decodable {
            struct Delta: Decodable { let type: String?, text: String?, stop_reason: String? }
            struct Problem: Decodable { let type: String }
            let type: String, delta: Delta?, error: Problem?
        }

        private(set) var isComplete = false

        mutating func read(_ line: String) throws -> String? {
            guard line.hasPrefix("data:"), let event = try? JSONDecoder().decode(Event.self, from: Data(line.dropFirst(5).utf8)) else { return nil }
            switch event.type {
            case "content_block_delta": return event.delta?.type == "text_delta" ? event.delta?.text : nil
            case "message_delta":
                switch event.delta?.stop_reason {
                case "refusal": throw AskFailure.refused
                case "max_tokens", "model_context_window_exceeded": throw AskFailure.tooLong
                default: return nil
                }
            case "message_stop": isComplete = true; return nil
            case "error": throw event.error?.type == "overloaded_error" ? AskFailure.busy : .other
            default: return nil
            }
        }
    }

    static func failure(status: Int, body: String) -> AskFailure {
        switch status {
        case 401, 403: .badKey
        case 402: .noCredit
        case 400 where body.contains("credit balance"): .noCredit
        case 429: .tooMany
        case 500...599: .busy
        default: .other
        }
    }

    static func written(for prompt: String, key: String) async throws -> String {
        try await stream([ChatMessage(role: .user, content: prompt)], key: key, system: writer).reduce("", +)
    }

    static func answer(to messages: [ChatMessage], key: String) -> AsyncThrowingStream<String, Error> { stream(messages, key: key, system: system) }

    private static func stream(_ messages: [ChatMessage], key: String, system: String) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let work = Task {
                do {
                    let session = URLSession(configuration: .ephemeral)
                    defer { session.finishTasksAndInvalidate() }
                    let (bytes, response) = try await session.bytes(for: request(messages, key: key, system: system))
                    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                    guard status == 200 else {
                        var body = ""
                        for try await line in bytes.lines where body.count < 4000 { body += line }
                        throw failure(status: status, body: body)
                    }
                    var reader = Reader()
                    for try await line in bytes.lines { if let text = try reader.read(line) { continuation.yield(text) } }
                    guard reader.isComplete else { throw AskFailure.offline }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error is URLError ? AskFailure.offline : error)
                }
            }
            continuation.onTermination = { _ in work.cancel() }
        }
    }
}
