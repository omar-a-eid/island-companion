import Foundation

/// The app's own program, started by an AI assistant with `mcp` or `hook`: it only passes messages to the running app.
enum Bridge {
    static let link = AppFolder.url.appending(path: "connector")

    /// Assistants start the connector through this link, so their setup survives moving the app.
    static func updateLink(to program: URL? = installedProgram) {
        guard let program, Bundle.main.bundleURL.pathExtension == "app",
              (try? FileManager.default.destinationOfSymbolicLink(atPath: link.path)) != program.path else { return }
        try? FileManager.default.createDirectory(at: AppFolder.url, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try? FileManager.default.removeItem(at: link)
        try? FileManager.default.createSymbolicLink(at: link, withDestinationURL: program)
    }

    /// macOS can run a downloaded app from a temporary folder that is gone after a restart.
    private static var installedProgram: URL? {
        guard let program = Bundle.main.executableURL, program.path.contains("/AppTranslocation/") else { return Bundle.main.executableURL }
        let installed = URL(filePath: "/Applications").appending(path: program.pathComponents.suffix(4).joined(separator: "/"))
        return FileManager.default.isExecutableFile(atPath: installed.path) ? installed : program
    }

    static func run(_ mode: String) -> Never {
        mode == "hook" ? hook() : mcp()
    }

    private static func mcp() -> Never {
        guard let socket = connect() ?? openApp() else {
            FileHandle.standardError.write(Data("Island Companion is not answering. Open it, then turn on Settings > AI assistants.\n".utf8))
            exit(1)
        }
        Thread.detachNewThread {
            pump(from: socket, to: STDOUT_FILENO)
            exit(0)
        }
        pump(from: STDIN_FILENO, to: socket)
        // Lets the last replies through after the assistant has closed its side.
        shutdown(socket, SHUT_WR)
        sleep(2)
        exit(0)
    }

    /// Never opens the app, never prints and never fails, so it can't disturb the session it reports on.
    private static func hook() -> Never {
        if let input = try? FileHandle.standardInput.readToEnd(), let event = SessionEvent(hookInput: input),
           let line = try? JSONEncoder().encode(["hook": event]), let socket = connect() {
            var line = line + [0x0A]
            line.withUnsafeMutableBytes { _ = writeAll($0.baseAddress!, $0.count, to: socket) }
        }
        exit(0)
    }

    private static func openApp() -> Int32? {
        let program = URL(filePath: CommandLine.arguments[0]).resolvingSymlinksInPath()
        let app = program.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        guard app.pathExtension == "app" else { return nil }
        let open = Process()
        open.executableURL = URL(filePath: "/usr/bin/open")
        open.arguments = ["-g", app.path]
        guard (try? open.run()) != nil else { return nil }
        for _ in 0..<20 {
            usleep(250_000)
            if let socket = connect() { return socket }
        }
        return nil
    }

    private static func connect() -> Int32? {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let path = LocalSocket.url().path
        guard path.utf8.count < MemoryLayout.size(ofValue: address.sun_path) else { return nil }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: path.utf8) }
        let descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
        let result = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard result == 0 else { close(descriptor); return nil }
        return descriptor
    }

    private static func pump(from source: Int32, to destination: Int32) {
        var buffer = [UInt8](repeating: 0, count: 65_536)
        while true {
            let count = read(source, &buffer, buffer.count)
            guard count > 0, buffer.withUnsafeBytes({ writeAll($0.baseAddress!, count, to: destination) }) else { return }
        }
    }

    private static func writeAll(_ bytes: UnsafeRawPointer, _ count: Int, to destination: Int32) -> Bool {
        var sent = 0
        while sent < count {
            let written = write(destination, bytes + sent, count - sent)
            guard written > 0 else { return false }
            sent += written
        }
        return true
    }
}
