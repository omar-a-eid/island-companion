import Foundation
import Testing
@testable import IslandCompanion

@MainActor @Suite struct ClaudeTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func event(_ name: String, _ kind: String? = nil, session: String = "s") -> SessionEvent { SessionEvent(session: session, folder: "api", name: name, kind: kind) }

    @Test func forwardsNothingPrivateFromAHook() throws {
        let hook = #"{"session_id":"s","cwd":"/Users/me/secret-client/api","hook_event_name":"UserPromptSubmit","prompt":"my password is hunter2","transcript_path":"/Users/me/t.jsonl","tool_input":{"command":"x"}}"#
        let sent = String(decoding: try JSONEncoder().encode(#require(SessionEvent(hookInput: Data(hook.utf8)))), as: UTF8.self)
        #expect(sent.contains("api") && !sent.contains("hunter2") && !sent.contains("secret-client") && !sent.contains("jsonl"))
        #expect(SessionEvent(hookInput: Data("nonsense".utf8)) == nil)
    }

    @Test func followsASessionAndSpeaksUpOnlyWhenItMatters() {
        let store = SessionStore()
        var notices: [Notice] = []
        store.show = { notices.append($0) }
        store.receive(event("UserPromptSubmit"), at: now)
        store.receive(event("Notification", "permission_prompt"), at: now + 10)
        #expect(store.foremost(at: now + 10)?.state == .waiting && notices.count == 1)
        store.receive(event("PostToolUse"), at: now + 20)
        store.receive(event("Notification", "auth_success"), at: now + 21)
        #expect(store.foremost(at: now + 21)?.state == .working)
        store.receive(event("Stop"), at: now + 120)
        #expect(notices.count == 2 && store.foremost(at: now + 120)?.state == .finished)
        store.receive(event("UserPromptSubmit"), at: now + 130)
        store.receive(event("Stop"), at: now + 135)
        #expect(notices.count == 2)
        #expect(store.foremost(at: now + 135 + 600) == nil)
        store.receive(event("SessionEnd"), at: now + 140)
        #expect(store.sessions.isEmpty)
    }

    @Test func theSessionThatWaitsComesFirst() {
        let store = SessionStore()
        store.receive(event("Notification", "permission_prompt", session: "a"), at: now)
        store.receive(event("UserPromptSubmit", session: "b"), at: now + 1)
        #expect(store.foremost(at: now + 2)?.id == "a")
        #expect(store.foremost(at: now + 3 * 3600) == nil)
    }

    @Test func anErrorIsNotCalledFinishedAndAnInterruptionIsQuiet() {
        let store = SessionStore()
        var titles: [String] = []
        store.show = { titles.append($0.title) }
        store.receive(event("UserPromptSubmit"), at: now)
        store.receive(event("StopFailure"), at: now + 60)
        #expect(store.sessions.first?.state == .failed && titles == ["Claude stopped with an error"])
        store.receive(event("UserPromptSubmit"), at: now + 70)
        store.receive(event("Interrupt"), at: now + 200)
        #expect(store.sessions.isEmpty && titles.count == 1)
    }

    // MARK: Ask Claude

    @Test func sendsTheDocumentedRequest() throws {
        let request = try ClaudeAPI.request([ChatMessage(role: .user, content: "hi")], key: "sk-ant-x")
        let body = try JSONDecoder().decode(JSONValue.self, from: #require(request.httpBody))
        #expect(request.url?.host() == "api.anthropic.com" && request.value(forHTTPHeaderField: "x-api-key") == "sk-ant-x")
        #expect(body["model"] == "claude-opus-5-6" && body["stream"] == true && body["messages"] == [["role": "user", "content": "hi"]])
        #expect(!String(decoding: request.httpBody!, as: UTF8.self).contains("sk-ant"))
    }

    @Test func readsAnAnswerAndNoticesWhenItFails() throws {
        var reader = ClaudeAPI.Reader()
        #expect(try reader.read("event: content_block_delta") == nil)
        #expect(try reader.read(#"data: {"type":"content_block_delta","index":1,"delta":{"type":"text_delta","text":"مرحبا"}}"#) == "مرحبا")
        #expect(try reader.read(#"data: {"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"x"}}"#) == nil)
        #expect(!reader.isComplete)
        _ = try reader.read(#"data: {"type":"message_stop"}"#)
        #expect(reader.isComplete)
        #expect(throws: AskFailure.refused) { try reader.read(#"data: {"type":"message_delta","delta":{"stop_reason":"refusal"}}"#) }
        #expect(throws: AskFailure.busy) { try reader.read(#"data: {"type":"error","error":{"type":"overloaded_error"}}"#) }
        #expect(ClaudeAPI.failure(status: 401, body: "") == .badKey && ClaudeAPI.failure(status: 400, body: "Your credit balance is too low") == .noCredit)
    }

    @Test func aClearedQuestionDoesNotEndTheNextOne() async {
        let item = KeychainItem(service: "io.github.island-companion.tests.\(UUID().uuidString)", account: "key")
        defer { try? item.delete() }
        let store = AskStore(key: item) { messages, _ in
            AsyncThrowingStream { stream in
                guard messages.last?.content == "second" else { return }
                stream.yield("Hello")
                stream.finish()
            }
        }
        #expect(store.saveKey("sk-ant-test"))
        let first = store.ask("first")
        await Task.yield()
        store.clear()
        let second = store.ask("second")
        await first?.value
        await second?.value
        #expect(store.messages.map(\.content) == ["second", "Hello"])
    }

    @Test func keepsTheKeyInTheKeychainAndDropsFailedQuestions() async {
        let item = KeychainItem(service: "io.github.island-companion.tests.\(UUID().uuidString)", account: "key")
        defer { try? item.delete() }
        let store = AskStore(key: item) { messages, key in
            AsyncThrowingStream { stream in
                #expect(key == "sk-ant-test")
                stream.yield("Hel")
                if messages.last?.content == "fail" { return stream.finish(throwing: AskFailure.offline) }
                stream.yield("lo")
                stream.finish()
            }
        }
        #expect(!store.hasKey && !store.saveKey("hello") && !store.saveKey("sk-ant-a b"))
        #expect(store.saveKey(" sk-ant-test\n") && store.hasKey)
        await store.ask("hi")?.value
        await store.ask("fail")?.value
        #expect(store.messages.map(\.content) == ["hi", "Hello"] && store.failure == .offline && !store.isAsking)
        store.deleteKey()
        #expect(!store.hasKey && store.messages.isEmpty)
    }
}
