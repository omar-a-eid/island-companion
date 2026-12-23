import Foundation

/// A YouTube tab in Safari. The script leaves every other tab's address and title inside Safari.
struct SafariTab: Codable, Equatable, Sendable {
    static let bundleID = "com.apple.Safari"
    let url: URL
    let title: String

    static func music() async throws -> [SafariTab] {
        let data = try await ScriptRunner.run("""
            const found = [];
            for (const window of Application(input).windows()) {
                const urls = window.tabs.url(), titles = window.tabs.name();
                urls.forEach((url, i) => { if (/^https:\\/\\/([a-z]+\\.)?youtube\\.com\\/watch\\?/.test(url ?? "")) found.push({ url, title: titles[i] ?? "" }); });
            }
            JSON.stringify(found);
            """, input: bundleID)
        return try JSONDecoder().decode([SafariTab].self, from: data)
    }

    /// Safari does not say which tab plays, but a video's tab carries its title.
    static func playing(_ song: NowPlaying, among tabs: [SafariTab]) -> SafariTab? {
        tabs.first { $0.title.contains(song.title) }
    }

    func address(at seconds: Double?) -> URL {
        guard let seconds, var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url }
        parts.queryItems = (parts.queryItems ?? []).filter { $0.name != "t" } + [URLQueryItem(name: "t", value: "\(Int(seconds))s")]
        return parts.url ?? url
    }
}
