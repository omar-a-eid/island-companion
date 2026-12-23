import AppKit
import Observation
import WebKit
import os

/// The music site inside the island. Off until the user turns it on, because it goes online.
/// The page outlives the view that shows it, so the music goes on while the island is closed.
@MainActor @Observable
final class MusicBrowser: NSObject {
    private static let onKey = "browsesMusic", siteKey = "musicSite"
    private static let logger = Logger(subsystem: "io.github.island-companion", category: "music")
    private static let zoom = 0.85
    /// YouTube Music turns away a page that does not name the Safari whose engine it runs on.
    private static let safariName: String? = {
        let safari = NSWorkspace.shared.urlForApplication(withBundleIdentifier: SafariTab.bundleID).flatMap(Bundle.init(url:))
        return (safari?.infoDictionary?["CFBundleShortVersionString"] as? String).map { "Version/\($0) Safari/605.1.15" }
    }()
    /// Holds a video back until the other player has stopped, so two songs never sound together.
    private static let takeTurns = """
        const cleared = new WeakSet();
        document.addEventListener("play", async ({ target }) => {
            if (cleared.delete(target) || target.muted) return;
            target.pause();
            await webkit.messageHandlers.willPlay.postMessage(null);
            cleared.add(target);
            target.play().catch(() => cleared.delete(target));
        }, true);
        """

    var isOn: Bool {
        didSet {
            defaults.set(isOn, forKey: Self.onKey)
            guard oldValue, !isOn else { return }
            close()
            Task { await WKWebsiteDataStore.default().removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast) }
        }
    }
    private(set) var site: MusicSite { didSet { defaults.set(site.rawValue, forKey: Self.siteKey) } }
    private(set) var page: WKWebView?
    private(set) var canGoBack = false
    private(set) var hasFailed = false

    @ObservationIgnored var safariTabs: () async throws -> [SafariTab] = SafariTab.music
    @ObservationIgnored private(set) var lookup: Task<Void, Never>?
    @ObservationIgnored var willPlay: () async -> Void = {}
    /// Never on screen. A page without a window is slowed until its music stops.
    @ObservationIgnored private lazy var shelter = NSWindow(
        contentRect: CGRect(origin: .zero, size: IslandGeometry.browsingSize), styleMask: .borderless, backing: .buffered, defer: true)
    @ObservationIgnored private var backObservation: NSKeyValueObservation?
    @ObservationIgnored private var wanted: URL?
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isOn = defaults.bool(forKey: Self.onKey)
        site = defaults.string(forKey: Self.siteKey).flatMap(MusicSite.init) ?? .youtube
    }

    /// Returns to the page left open, or starts at the site's first one.
    func resume() {
        if page == nil, lookup == nil { load(site.home) }
    }

    /// Carries on here with the video Safari is playing, from the same moment.
    func follow(_ song: NowPlaying?) {
        guard isOn, let song, song.isPlaying, song.bundleID == SafariTab.bundleID else { return }
        lookup?.cancel()
        lookup = Task {
            var tab: SafariTab?
            do {
                tab = SafariTab.playing(song, among: try await safariTabs())
            } catch {
                Self.logger.error("Safari's tabs could not be read: \(error)")
            }
            guard !Task.isCancelled else { return }
            lookup = nil
            guard let tab else { return resume() }
            site = MusicSite(of: tab.url)
            load(tab.address(at: song.position(at: .now)))
        }
    }

    func search(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        load(text.isEmpty ? site.home : site.search(text))
    }

    func choose(_ site: MusicSite, searching text: String) {
        guard site != self.site else { return }
        self.site = site
        search(text)
    }

    func show(in view: NSView) {
        guard let page else { return }
        page.frame = view.bounds
        page.autoresizingMask = [.width, .height]
        view.addSubview(page)
    }

    /// The next view may already have taken the page.
    func hide(from view: NSView) {
        if let page, page.superview === view, let shelter = shelter.contentView { show(in: shelter) }
    }

    func goBack() { page?.goBack() }
    func retry() { load(wanted ?? site.home) }

    func close() {
        endLookup()
        backObservation = nil
        page?.stopLoading()
        // Messages hold their handler, and a page left playing would outlast its view.
        page?.configuration.userContentController.removeAllScriptMessageHandlers()
        page?.loadHTMLString("", baseURL: nil)
        page?.removeFromSuperview()
        (page, wanted, canGoBack, hasFailed) = (nil, nil, false, false)
    }

    private func load(_ url: URL) {
        guard isOn else { return }
        endLookup()
        (wanted, hasFailed) = (url, false)
        if page == nil {
            page = makePage()
            shelter.contentView.map(show(in:))
        }
        page?.load(URLRequest(url: url))
    }

    func endLookup() {
        lookup?.cancel()
        lookup = nil
    }

    private func makePage() -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.applicationNameForUserAgent = Self.safariName
        configuration.mediaTypesRequiringUserActionForPlayback = []
        let content = configuration.userContentController
        content.addUserScript(WKUserScript(source: Self.takeTurns, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .defaultClient))
        content.addScriptMessageHandler(self, contentWorld: .defaultClient, name: "willPlay")
        let page = WKWebView(frame: .zero, configuration: configuration)
        page.navigationDelegate = self
        page.uiDelegate = self
        page.allowsBackForwardNavigationGestures = true
        page.pageZoom = Self.zoom
        page.appearance = NSAppearance(named: .darkAqua)
        page.underPageBackgroundColor = .black
        backObservation = page.observe(\.canGoBack) { [weak self] page, _ in
            MainActor.assumeIsolated { self?.canGoBack = page.canGoBack }
        }
        return page
    }

    private func openOutside(_ url: URL?) {
        if let url, ["http", "https"].contains(url.scheme) { NSWorkspace.shared.open(url) }
    }

    private func failed(_ error: any Error) {
        // A newer page, or one sent to the browser, ends the load before it.
        let error = error as NSError
        guard error.code != NSURLErrorCancelled, error.domain != "WebKitErrorDomain" else { return }
        Self.logger.error("The music site failed: \(error.domain) \(error.code)")
        hasFailed = true
    }
}

extension MusicBrowser: WKScriptMessageHandlerWithReply {
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) async -> (Any?, String?) {
        await willPlay()
        return (true, nil)
    }
}

extension MusicBrowser: WKNavigationDelegate, WKUIDelegate {
    func webView(_ page: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let frame = action.targetFrame, frame.isMainFrame, let url = action.request.url, url.scheme != "about" else { return .allow }
        if MusicSite.opensInside(url) { return .allow }
        openOutside(url)
        return .cancel
    }

    /// Links that ask for a new window stay in this one.
    func webView(_ page: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url, MusicSite.opensInside(url) { page.load(action.request) } else { openOutside(action.request.url) }
        return nil
    }

    func webView(_ page: WKWebView, didCommit navigation: WKNavigation?) { hasFailed = false }
    func webView(_ page: WKWebView, didFailProvisionalNavigation navigation: WKNavigation?, withError error: any Error) { failed(error) }
    func webView(_ page: WKWebView, didFail navigation: WKNavigation?, withError error: any Error) { failed(error) }
    func webViewWebContentProcessDidTerminate(_ page: WKWebView) { page.reload() }
}
