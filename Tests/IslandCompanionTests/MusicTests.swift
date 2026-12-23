import Foundation
import Testing
@testable import IslandCompanion

@Suite struct MusicSiteTests {
    @Test(arguments: MusicSite.allCases) func aSearchKeepsEveryCharacter(site: MusicSite) throws {
        let text = "فيروز & friends = 100% + #1"
        let url = site.search(text)
        let items = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        #expect(items.map(\.value) == [text] && MusicSite.opensInside(url))
    }

    @Test(arguments: [
        ("https://www.youtube.com/watch?v=1", true), ("https://accounts.google.com/signin", true), ("https://accounts.google.co.uk/x", true), ("https://accounts.google.ae/x", true),
        ("https://accounts.google.evil.com/", false), ("https://notyoutube.com/", false), ("https://youtube.com.evil.com/", false), ("http://www.youtube.com/", false),
        ("https://www.google.com/", false), ("javascript:alert(1)", false),
    ])
    func onlyTheSiteAndItsSignInOpenInside(address: String, isInside: Bool) throws {
        #expect(MusicSite.opensInside(try #require(URL(string: address))) == isInside)
    }
}

@Suite struct SafariTabTests {
    private func tab(_ title: String, _ id: String) -> SafariTab { SafariTab(url: URL(string: "https://www.youtube.com/watch?v=\(id)&t=5s")!, title: title) }

    @Test func findsTheTabThatPlaysAndNeverGuesses() {
        let song = NowPlaying(title: "أغنية", isPlaying: true), a = tab("Talk - YouTube", "a"), b = tab("(3) أغنية - YouTube", "b")
        #expect(SafariTab.playing(song, among: [a, b]) == b)
        #expect(SafariTab.playing(song, among: [a]) == nil && SafariTab.playing(song, among: []) == nil)
    }

    @Test func carriesOnFromTheSameMoment() {
        #expect(tab("x", "a").address(at: 83.6).absoluteString == "https://www.youtube.com/watch?v=a&t=83s")
        #expect(tab("x", "a").address(at: nil).absoluteString == "https://www.youtube.com/watch?v=a&t=5s")
    }
}

@MainActor @Suite struct MusicBrowserTests {
    @Test func onlyAVideoPlayingInSafariIsLookedFor() throws {
        let browser = MusicBrowser(defaults: try #require(UserDefaults(suiteName: "music-\(UUID().uuidString)")))
        let song = NowPlaying(title: "a", bundleID: SafariTab.bundleID, isPlaying: true)
        browser.safariTabs = { [] }
        browser.follow(song)
        #expect(browser.lookup == nil)
        browser.isOn = true
        browser.follow(NowPlaying(title: "a", bundleID: "com.apple.Music", isPlaying: true))
        browser.follow(NowPlaying(title: "a", bundleID: SafariTab.bundleID, isPlaying: false))
        #expect(browser.lookup == nil)
        browser.follow(song)
        #expect(browser.lookup != nil)
        browser.close()
        #expect(browser.lookup == nil)
    }

    @Test func nothingLoadsUntilTurnedOn() throws {
        let browser = MusicBrowser(defaults: try #require(UserDefaults(suiteName: "music-\(UUID().uuidString)")))
        browser.resume()
        browser.search("fairuz")
        #expect(browser.page == nil)
    }

    @Test func searchOffersToPlayOnlyWhenTurnedOn() {
        #expect(!IslandSearch().results(for: "fairuz").contains(.play("fairuz")))
        #expect(IslandSearch(canPlay: true).results(for: "fairuz").contains(.play("fairuz")))
    }

    @Test func theSiteLeavesWithItsPageAndWithTheIsland() {
        let model = IslandModel()
        model.browse()
        #expect(model.isExpanded && model.tab == .nowPlaying && model.isBrowsing)
        model.open(.tasks)
        #expect(!model.isBrowsing)
        model.browse()
        model.collapse()
        #expect(!model.isBrowsing)
    }

    @Test func aQuestionFromMacOSDoesNotCloseTheSite() {
        let model = IslandModel()
        model.browse()
        model.isWaiting = { true }
        model.keyboardLeft()
        #expect(model.isExpanded && model.isBrowsing)
        model.isWaiting = { false }
        model.keyboardLeft()
        #expect(!model.isExpanded)
    }

    @Test func aSiteInUseStaysOpenWhenThePointerLeaves() async {
        let model = IslandModel()
        model.delays = .none
        model.browse()
        model.hoverChanged(false)
        await model.pending?.value
        #expect(model.isExpanded)
        model.hasKeyboard = { false }
        model.hoverChanged(false)
        await model.pending?.value
        #expect(!model.isExpanded)
    }
}
