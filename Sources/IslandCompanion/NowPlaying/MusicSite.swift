import Foundation

enum MusicSite: String, CaseIterable, Identifiable {
    case youtube, youtubeMusic

    var id: Self { self }

    init(of url: URL) { self = url.host() == MusicSite.youtubeMusic.home.host() ? .youtubeMusic : .youtube }

    var name: String {
        switch self {
        case .youtube: "YouTube"
        case .youtubeMusic: "YouTube Music"
        }
    }

    var home: URL {
        switch self {
        case .youtube: URL(string: "https://www.youtube.com/")!
        case .youtubeMusic: URL(string: "https://music.youtube.com/")!
        }
    }

    func search(_ text: String) -> URL {
        switch self {
        case .youtube: home.appending(path: "results").appending(queryItems: [URLQueryItem(name: "search_query", value: text)])
        case .youtubeMusic: home.appending(path: "search").appending(queryItems: [URLQueryItem(name: "q", value: text)])
        }
    }

    /// Google signs in through its own address and the country's. Anything else belongs in the browser.
    static func opensInside(_ url: URL) -> Bool {
        guard url.scheme == "https", let host = url.host()?.lowercased() else { return false }
        return host == "youtube.com" || host.hasSuffix(".youtube.com") || host.wholeMatch(of: /accounts\.google\.(com|[a-z]{2}|com?\.[a-z]{2})/) != nil
    }
}
