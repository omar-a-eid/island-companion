import Foundation

/// What the bridge process reports, one per line.
enum PlayerMessage: Equatable, Sendable, Decodable {
    case state(NowPlaying?)
    case cover(track: String, image: Data)

    private enum Key: CodingKey { case state, cover }
    private struct Cover: Decodable { let track: String; let image: Data }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        if container.contains(.cover) {
            let cover = try container.decode(Cover.self, forKey: .cover)
            self = .cover(track: cover.track, image: cover.image)
        } else {
            self = .state(try container.decodeIfPresent(NowPlaying.self, forKey: .state))
        }
    }
}

/// macOS tells only Apple's own programs what is playing, so the bridge library runs inside the system's perl.
/// It ends by itself when `input` closes, which happens even if the island crashes.
@MainActor
final class PlayerBridge {
    private static let loader = """
        require DynaLoader;
        my $library = DynaLoader::dl_load_file($ARGV[0], 0) or die DynaLoader::dl_error();
        my $run = DynaLoader::dl_find_symbol($library, "player_bridge_run") or die "no entry point";
        DynaLoader::dl_install_xsub("main::run", $run);
        run();
        """
    private var input: Pipe?

    private static var library: URL? {
        let name = "libPlayerBridge.dylib"
        return [Bundle.main.privateFrameworksURL, Bundle.main.executableURL?.deletingLastPathComponent()]
            .compactMap { $0?.appending(path: name) }
            .first { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// Reports until the bridge process ends.
    func run(_ receive: (PlayerMessage) -> Void) async throws {
        guard let library = Self.library else { throw CocoaError(.fileNoSuchFile) }
        let process = Process(), input = Pipe(), output = Pipe()
        process.executableURL = URL(filePath: "/usr/bin/perl")
        process.arguments = ["-e", Self.loader, library.path]
        process.environment = [:]
        (process.standardInput, process.standardOutput, process.standardError) = (input, output, FileHandle.nullDevice)
        try process.run()
        self.input = input
        defer { self.input = nil }
        for try await line in output.fileHandleForReading.bytes.lines {
            if let message = try? JSONDecoder().decode(PlayerMessage.self, from: Data(line.utf8)) { receive(message) }
        }
    }

    func send(_ command: PlayerCommand) { write("c \(command.rawValue)") }
    func seek(to seconds: Double) { write("s \(seconds)") }

    private func write(_ line: String) {
        try? input?.fileHandleForWriting.write(contentsOf: Data("\(line)\n".utf8))
    }
}
