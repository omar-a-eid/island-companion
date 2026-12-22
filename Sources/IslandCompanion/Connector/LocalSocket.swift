import Foundation
import Network
import os
import Synchronization

/// A door only this macOS account can open: a socket file in a private folder, with no network port.
final class LocalSocket: Sendable {
    typealias Handler = @Sendable (Data) async -> Data?

    static let longestLine = 4 * 1024 * 1024
    private static let logger = Logger(subsystem: "io.github.island-companion", category: "connector")
    private let listener: NWListener
    private let open = Open()

    private final class Open: Sendable {
        let connections = Mutex<[ObjectIdentifier: NWConnection]>([:])
    }

    static func url(in folder: URL = AppFolder.url) -> URL { folder.appending(path: "island.sock") }

    init(url: URL, handler: @escaping Handler) throws {
        let folder = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        try? FileManager.default.removeItem(at: url)
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .unix(path: url.path)
        listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { [open] connection in
            open.connections.withLock { $0[ObjectIdentifier(connection)] = connection }
            connection.start(queue: .global(qos: .userInitiated))
            Task {
                await Self.serve(connection, handler)
                _ = open.connections.withLock { $0.removeValue(forKey: ObjectIdentifier(connection)) }
            }
        }
        listener.stateUpdateHandler = { if case .failed(let error) = $0 { Self.logger.error("Connector stopped: \(error)") } }
        listener.start(queue: .global(qos: .userInitiated))
    }

    /// Also cuts off assistants that are already connected.
    func stop() {
        listener.cancel()
        open.connections.withLock { connections in
            connections.values.forEach { $0.cancel() }
            connections = [:]
        }
    }

    private static func serve(_ connection: NWConnection, _ handler: Handler) async {
        defer { connection.cancel() }
        var buffer = Data()
        while let chunk = await receive(connection) {
            buffer.append(chunk)
            while let end = buffer.firstIndex(of: 0x0A) {
                let line = Data(buffer[buffer.startIndex..<end])
                buffer = Data(buffer[buffer.index(after: end)...])
                if !line.isEmpty, let reply = await handler(line) { await send(reply + [0x0A], connection) }
            }
            guard buffer.count <= longestLine else { return }
        }
    }

    private static func receive(_ connection: NWConnection) async -> Data? {
        await withCheckedContinuation { continuation in
            connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { data, _, _, _ in continuation.resume(returning: data) }
        }
    }

    private static func send(_ data: Data, _ connection: NWConnection) async {
        await withCheckedContinuation { continuation in
            connection.send(content: data, completion: .contentProcessed { _ in continuation.resume() })
        }
    }
}
