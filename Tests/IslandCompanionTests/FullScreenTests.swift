import Testing
@testable import IslandCompanion

/// The shape macOS reports, with the types seen on a Mac: 0 for a desktop, 4 for an app in full screen.
@Suite struct FullScreenTests {
    private func display(_ id: String, showing type: Int) -> [String: Any] {
        ["Display Identifier": id, "Current Space": ["type": type], "Spaces": [["type": 0], ["type": 4]]]
    }

    @Test func onlyAFullScreenSpaceOnThisDisplayCounts() {
        #expect(FullScreenApp.isFullScreen(display: "A", in: [display("A", showing: 4), display("B", showing: 0)]))
        #expect(!FullScreenApp.isFullScreen(display: "A", in: [display("A", showing: 0), display("B", showing: 4)]))
    }

    @Test func sharedSpacesAcrossDisplaysAreOneEntry() {
        #expect(FullScreenApp.isFullScreen(display: "A", in: [display("Main", showing: 4)]))
    }

    @Test func anUnreadableListMeansNo() {
        #expect(!FullScreenApp.isFullScreen(display: "A", in: []))
        #expect(!FullScreenApp.isFullScreen(display: "A", in: [["Display Identifier": "A"]]))
    }
}
