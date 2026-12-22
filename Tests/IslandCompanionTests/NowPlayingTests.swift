import AppKit
import Testing
@testable import IslandCompanion

@MainActor @Suite struct NowPlayingTests {
    private func song(_ track: String, isPlaying: Bool = true) -> PlayerMessage {
        .state(NowPlaying(title: track, track: track, isPlaying: isPlaying))
    }

    private var cover: Data {
        let image = NSImage(size: NSSize(width: 4, height: 4), flipped: false) { rect in NSColor.red.setFill(); rect.fill(); return true }
        return image.tiffRepresentation ?? Data()
    }

    @Test func readsWhatTheBridgeSends() throws {
        func decode(_ line: String) throws -> PlayerMessage { try JSONDecoder().decode(PlayerMessage.self, from: Data(line.utf8)) }
        #expect(try decode(#"{"state":null}"#) == .state(nil))
        #expect(try decode(#"{"state":{"title":"أغنية","track":"a","isPlaying":true}}"#) == .state(NowPlaying(title: "أغنية", track: "a", isPlaying: true)))
        #expect(try decode(#"{"cover":{"track":"a","image":"AAE="}}"#) == .cover(track: "a", image: Data([0, 1])))
    }

    @Test func aCoverNeverShowsOnAnotherSong() {
        let store = PlayerStore()
        store.receive(song("a"))
        store.receive(.cover(track: "a", image: cover))
        #expect(store.artwork != nil && store.tint != nil)
        store.receive(song("b"))
        #expect(store.artwork == nil && store.tint == nil)
        store.receive(.cover(track: "a", image: cover))
        #expect(store.artwork == nil)
    }

    @Test func leavesTheNotchAWhileAfterAPause() async {
        let store = PlayerStore(pauseTime: .milliseconds(30))
        store.receive(song("a", isPlaying: false))
        #expect(!store.isLive)
        store.receive(song("a"))
        store.receive(song("a", isPlaying: false))
        #expect(store.isLive)
        await withCheckedContinuation { done in
            withObservationTracking { _ = store.isLive } onChange: { done.resume() }
        }
        store.receive(song("a"))
        store.receive(.state(nil))
        #expect(!store.isLive)
    }

    @Test func skippingStaysInsideTheSong() {
        let store = PlayerStore()
        store.receive(.state(NowPlaying(title: "a", track: "a", isPlaying: false, duration: 60, elapsed: 55)))
        store.skip(by: 10)
        #expect(store.current?.elapsed == 60)
        store.skip(by: -100)
        #expect(store.current?.elapsed == 0)
        store.receive(.state(NowPlaying(title: "Live radio", track: "b", isPlaying: true)))
        store.skip(by: 10)
        #expect(store.current?.elapsed == nil)
    }

    @Test func darkCoversStayReadableAndGreyStaysGrey() {
        #expect(CoverColor.readable(red: 0.05, green: 0.05, blue: 0.2).brightnessComponent >= 0.9)
        #expect(CoverColor.readable(red: 0.3, green: 0.3, blue: 0.3).saturationComponent < 0.05)
    }

    @Test func readsTheRealVolumeAndIgnoresOutputsWithoutOne() {
        let store = VolumeStore()
        store.set(0.5)
        #expect(store.level == nil)
        store.start()
        #expect(store.level.map { (0...1).contains($0) } ?? true)
    }
}
