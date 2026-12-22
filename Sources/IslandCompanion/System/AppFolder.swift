import Foundation

/// The app's own files: `~/Library/Application Support/Island Companion`.
enum AppFolder {
    static let url: URL = {
        #if DEBUG
        if let folder = ProcessInfo.processInfo.environment["ISLAND_FOLDER"] { return URL(filePath: folder, directoryHint: .isDirectory) }
        #endif
        return URL.applicationSupportDirectory.appending(path: "Island Companion", directoryHint: .isDirectory)
    }()
}

/// One value in one JSON file. A file that can't be read is set aside, never overwritten.
struct JSONFile<Value: Codable> {
    let url: URL

    func load() throws -> Value? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let data = try Data(contentsOf: url)
        do {
            return try JSONDecoder().decode(Value.self, from: data)
        } catch {
            try FileManager.default.moveItem(at: url, to: url.deletingPathExtension().appendingPathExtension("unreadable-\(UUID().uuidString.prefix(8)).json"))
            throw error
        }
    }

    func save(_ value: Value) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try JSONEncoder().encode(value).write(to: url, options: .atomic)
    }
}
