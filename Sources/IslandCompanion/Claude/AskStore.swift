import Foundation
import Observation
import os

/// A short conversation with Claude, on the user's own API key. Nothing is kept after the app quits.
@MainActor @Observable
final class AskStore {
    typealias Answer = @Sendable ([ChatMessage], String) -> AsyncThrowingStream<String, Error>

    private static let logger = Logger(subsystem: "io.github.island-companion", category: "ask")

    private(set) var messages: [ChatMessage] = []
    private(set) var failure: AskFailure?
    private(set) var hasKey: Bool
    private(set) var isAsking = false
    @ObservationIgnored private let key: KeychainItem
    @ObservationIgnored private let answer: Answer
    @ObservationIgnored private var asking: Task<Void, Never>?

    init(key: KeychainItem = KeychainItem(service: "io.github.island-companion", account: "claude-api-key"), answer: @escaping Answer = ClaudeAPI.answer) {
        (self.key, self.answer, hasKey) = (key, answer, key.exists)
    }

    func saveKey(_ text: String) -> Bool {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.hasPrefix("sk-ant-"), !text.contains(where: \.isWhitespace) else { return false }
        return change { try key.save(text) }
    }

    func deleteKey() {
        clear()
        _ = change { try key.delete() }
    }

    private func change(_ work: () throws -> Void) -> Bool {
        defer { hasKey = key.exists }
        do {
            try work()
            failure = nil
            return true
        } catch {
            Self.logger.error("Keychain refused: \(error)")
            return false
        }
    }

    @discardableResult
    func ask(_ question: String) -> Task<Void, Never>? {
        let question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isAsking, !question.isEmpty else { return nil }
        guard let secret = try? key.read() else {
            failure = .badKey
            return nil
        }
        (isAsking, failure) = (true, nil)
        messages.append(ChatMessage(role: .user, content: question))
        let sent = messages
        asking = Task { [weak self, answer] in
            do {
                for try await text in answer(sent, secret) {
                    guard let self, !Task.isCancelled else { return }
                    self.append(text)
                }
                guard !Task.isCancelled else { return }
                self?.finish(nil)
            } catch {
                guard !Task.isCancelled else { return }
                self?.finish(error as? AskFailure ?? .other)
            }
        }
        return asking
    }

    /// One request outside the conversation.
    func write(_ prompt: String) async throws -> String {
        guard let secret = try? key.read() else { throw AskFailure.badKey }
        return try await ClaudeAPI.written(for: prompt, key: secret)
    }

    func clear() {
        asking?.cancel()
        (messages, failure, isAsking) = ([], nil, false)
    }

    private func append(_ text: String) {
        if messages.last?.role == .assistant { messages[messages.count - 1].content += text } else { messages.append(ChatMessage(role: .assistant, content: text)) }
    }

    /// A question without a full answer leaves the conversation, so the next one starts from complete turns.
    private func finish(_ failure: AskFailure?) {
        guard isAsking else { return }
        (isAsking, self.failure) = (false, failure)
        if failure != nil || messages.last?.role != .assistant, let question = messages.lastIndex(where: { $0.role == .user }), failure != .tooLong {
            messages.removeSubrange(question...)
        }
    }
}
