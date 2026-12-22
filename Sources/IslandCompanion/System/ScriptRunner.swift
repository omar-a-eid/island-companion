import Foundation

/// Runs JavaScript for Automation in Apple's osascript, in its own process so a slow answer never blocks the island.
/// `input` arrives through standard input: arguments are visible to every process on the Mac.
enum ScriptRunner {
    enum Failure: Error { case notAllowed, script(String) }

    private static let timeout = Duration.seconds(90)
    private static let readInput = """
        ObjC.import("Foundation");
        const input = JSON.parse(ObjC.unwrap($.NSString.alloc.initWithDataEncoding(
            $.NSFileHandle.fileHandleWithStandardInput.readDataToEndOfFile, $.NSUTF8StringEncoding)));

        """

    static func run(_ script: String, input: some Encodable & Sendable) async throws -> Data {
        try await execute(readInput + script, JSONEncoder().encode(input))
    }

    @concurrent
    private static func execute(_ script: String, _ input: Data) async throws -> Data {
        let process = Process()
        let (stdin, stdout, stderr) = (Pipe(), Pipe(), Pipe())
        process.executableURL = URL(filePath: "/usr/bin/osascript")
        process.arguments = ["-l", "JavaScript", "-e", script]
        (process.standardInput, process.standardOutput, process.standardError) = (stdin, stdout, stderr)
        try process.run()
        let pid = process.processIdentifier
        let watchdog = Task {
            try await Task.pause(for: timeout)
            kill(pid, SIGTERM)
        }
        defer { watchdog.cancel() }
        try stdin.fileHandleForWriting.write(contentsOf: input)
        try stdin.fileHandleForWriting.close()
        let output = try stdout.fileHandleForReading.readToEnd() ?? Data()
        let message = String(decoding: try stderr.fileHandleForReading.readToEnd() ?? Data(), as: UTF8.self)
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw message.contains("-1743") ? Failure.notAllowed : Failure.script(message)
        }
        return output
    }
}
