import Foundation
import Network
import os

/// A door only this macOS account can open: a socket file in a private folder, with no network port.
final class LocalSocket: Sendable {
    typealias Handler = @Sendable (Data) async -> Data?

    static let longestLine = 4 * 1024 * 1024
    private static let logger = Logger(subsystem: "io.github.island-companion", category: "connector")
    private let listener: NWListener

    static func url(in folder: URL = AppFolder.url) -> URL { folder.appending(path: "island.sock") }

    init(url: URL, handler: @escaping Handler) throws {
        let folder = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        try? FileManager.default.removeItem(at: url)
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .unix(path: url.path)
        listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { connection in
            connection.start(queue: .global(qos: .userInitiated))
            Task { await Self.serve(connection, handler) }
        }
        listener.stateUpdateHandler = { if case .failed(let error) = $0 { Self.logger.error("Connector stopped: \(error)") } }
        listener.start(queue: .global(qos: .userInitiated))
    }

    func stop() { listener.cancel() }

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
