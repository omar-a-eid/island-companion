import Foundation
import Observation
import os

/// Lets AI assistants on this Mac reach the island, once the user has turned it on.
@MainActor @Observable
final class ConnectorStore {
    private static let key = "connectsAssistants"

    var isOn: Bool {
        didSet {
            defaults.set(isOn, forKey: Self.key)
            isOn ? start() : stop()
        }
    }
    private(set) var hasFailed = false
    @ObservationIgnored var handler: LocalSocket.Handler?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let url: URL
    @ObservationIgnored private var socket: LocalSocket?

    init(defaults: UserDefaults = .standard, folder: URL = AppFolder.url) {
        (self.defaults, url) = (defaults, LocalSocket.url(in: folder))
        isOn = defaults.bool(forKey: Self.key)
    }

    func start() {
        guard isOn, socket == nil, let handler else { return }
        do {
            socket = try LocalSocket(url: url, handler: handler)
            hasFailed = false
        } catch {
            Logger(subsystem: "io.github.island-companion", category: "connector").error("Connector could not start: \(error)")
            hasFailed = true
        }
    }

    private func stop() {
        socket?.stop()
        socket = nil
        try? FileManager.default.removeItem(at: url)
    }
}

extension Stores {
    /// Assistants' requests and Claude Code's session events arrive through the same door.
    func openConnector() {
        let tools = IslandTools(stores: self), sessions = sessions
        let server = MCPServer(instructions: IslandTools.instructions, tools: IslandTools.all) { try await tools.call($0, $1) }
        connector.handler = { line in
            if let event = try? JSONDecoder().decode([String: SessionEvent].self, from: line)["hook"] {
                await sessions.receive(event)
                return nil
            }
            return await server.reply(to: line)
        }
        connector.start()
    }
}
