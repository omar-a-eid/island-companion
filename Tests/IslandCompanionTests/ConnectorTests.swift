import Foundation
import Testing
@testable import IslandCompanion

@MainActor @Suite struct ConnectorTests {
    private let folder = URL.temporaryDirectory.appending(path: "c-\(UUID().uuidString.prefix(8))")

    private func stores() -> Stores { Stores(defaults: UserDefaults(suiteName: folder.lastPathComponent)!, folder: folder, ask: AskStore(key: KeychainItem(service: folder.path, account: "none"))) }

    private func server(_ stores: Stores) -> MCPServer {
        let tools = IslandTools(stores: stores)
        return MCPServer(instructions: "", tools: IslandTools.all) { try await tools.call($0, $1) }
    }

    private func send(_ json: String, to server: MCPServer) async throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: #require(await server.reply(to: Data(json.utf8))))
    }

    private func call(_ name: String, _ arguments: String, on server: MCPServer) async throws -> (text: String, isError: Bool) {
        let reply = try await send(#"{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"\#(name)","arguments":\#(arguments)}}"#, to: server)
        guard case .array(let content) = reply["result"]?["content"] else { return ("", true) }
        return (content.first?["text"]?.text ?? "", reply["result"]?["isError"] == true)
    }

    @Test func speaksToClientsBeforeAndAfterTheHandshakeWasDropped() async throws {
        let server = server(stores())
        let old = try await send(#"{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}"#, to: server)
        #expect(old["result"]?["protocolVersion"] == "2025-06-18" && old["id"] == 0)
        #expect(await server.reply(to: Data(#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#.utf8)) == nil)
        let new = try await send(#"{"jsonrpc":"2.0","id":"a","method":"server/discover","params":{"_meta":{"io.modelcontextprotocol/protocolVersion":"2026-07-28"}}}"#, to: server)
        #expect(new["result"]?["supportedVersions"] == ["2026-07-28"] && new["id"] == "a")
        let future = try await send(#"{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{"_meta":{"io.modelcontextprotocol/protocolVersion":"2030-01-01"}}}"#, to: server)
        #expect(future["error"]?["code"] == -32022)
        #expect(try await send(#"{"jsonrpc":"2.0","id":3,"method":"resources/list"}"#, to: server)["error"]?["code"] == -32601)
        #expect(try await send("{broken", to: server)["error"]?["code"] == -32700)
    }

    @Test func offersNoWayToDelete() {
        #expect(!IslandTools.all.contains { $0.name.contains("delete") || $0.name.contains("remove") })
    }

    @Test func addsCardsOnceAndRefusesBadInput() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let stores = stores(), server = server(stores)
        let cards = #"{"cards":[{"question":"ما عاصمة عُمان؟","answer":"مسقط","deck":"جغرافيا"},{"question":"q","answer":"a"}]}"#
        #expect(try await call("add_flashcards", cards, on: server).text == "Added 2, skipped 0 already there.")
        #expect(try await call("add_flashcards", cards, on: server).text == "Added 0, skipped 2 already there.")
        #expect(try await call("list_flashcards", #"{"deck":"جغرافيا"}"#, on: server).text.contains("مسقط"))
        for bad in [#"{"cards":[]}"#, #"{"cards":[{"question":" ","answer":"a"}]}"#, #"{"cards":"x"}"#, "{}"] {
            #expect(try await call("add_flashcards", bad, on: server).isError)
        }
        #expect(stores.cards.cards.count == 2)
        #expect(try await call("start_timer", #"{"minutes":-1}"#, on: server).isError && stores.timers.current == nil)
        #expect(try await call("start_timer", #"{"minutes":10,"title":"Tea"}"#, on: server).isError == false && stores.timers.current?.title == "Tea")
        stores.timers.stop()
    }

    @Test func saysHowToConnectRemindersInsteadOfFailingSilently() async throws {
        let result = try await call("add_task", #"{"title":"x"}"#, on: server(stores()))
        #expect(result.isError && result.text.contains("Connect"))
    }

    @Test func readsLocalAndZonedDates() throws {
        let calendar = Calendar.current
        let local = try IslandTools.date("2027-01-31T15:00")
        #expect(calendar.dateComponents([.month, .day, .hour], from: local.date) == DateComponents(month: 1, day: 31, hour: 15) && !local.isAllDay)
        #expect(try IslandTools.date("2027-01-31T15:00:00Z").date == Date(timeIntervalSince1970: 1_801_407_600))
        #expect(try IslandTools.date("2027-01-31T15:00+04:00").date == Date(timeIntervalSince1970: 1_801_393_200))
        let day = try IslandTools.date("2027-01-31")
        #expect(day.isAllDay && calendar.component(.day, from: day.date) == 31)
        for bad in ["tomorrow", "2027-13-40", ""] { #expect(throws: ToolError.self) { try IslandTools.date(bad) } }
    }

    /// Netcat stands in for an assistant's connection.
    private func connect(to url: URL) async throws -> (client: Process, input: FileHandle, output: FileHandle) {
        for _ in 0..<100 where !FileManager.default.fileExists(atPath: url.path) { try await Task.sleep(for: .milliseconds(10)) }
        let client = Process(), output = Pipe(), input = Pipe()
        client.executableURL = URL(filePath: "/usr/bin/nc")
        (client.arguments, client.standardInput, client.standardOutput) = (["-U", "-w", "2", url.path], input, output)
        try client.run()
        return (client, input.fileHandleForWriting, output.fileHandleForReading)
    }

    private func read(_ count: Int, from output: FileHandle) -> String {
        var received = Data()
        while received.count < count, case let chunk = output.availableData, !chunk.isEmpty { received += chunk }
        return String(decoding: received, as: UTF8.self)
    }

    @Test func joinsSplitMessagesInAPrivateFolder() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let socket = try LocalSocket(url: LocalSocket.url(in: folder)) { $0 + Data("!".utf8) }
        defer { socket.stop() }
        #expect(try FileManager.default.attributesOfItem(atPath: folder.path)[.posixPermissions] as? Int == 0o700)
        let (client, input, output) = try await connect(to: LocalSocket.url(in: folder))
        input.write(Data("one\ntw".utf8))
        input.write(Data("o\n".utf8))
        #expect(read(10, from: output) == "one!\ntwo!\n")
        client.terminate()
    }

    @Test func turningItOffCutsOffAConnectedAssistant() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ConnectorStore(defaults: UserDefaults(suiteName: folder.lastPathComponent)!, folder: folder)
        store.handler = { $0 + Data("!".utf8) }
        store.isOn = true
        let (client, input, output) = try await connect(to: LocalSocket.url(in: folder))
        input.write(Data("one\n".utf8))
        #expect(read(5, from: output) == "one!\n")
        store.isOn = false
        signal(SIGPIPE, SIG_IGN)
        try? input.write(contentsOf: Data("two\n".utf8))
        #expect(read(1, from: output).isEmpty)
        #expect(!FileManager.default.fileExists(atPath: LocalSocket.url(in: folder).path))
        client.terminate()
    }
}
