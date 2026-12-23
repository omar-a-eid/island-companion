import AppKit
import Testing
@testable import IslandCompanion

@Suite struct SwipeTests {
    @Test(arguments: [(250.0, 0.0, 1), (60, 0, 0), (60, 1200, 1), (-60, -1200, -1), (250, -1500, 0)])
    func landsWhereTheFingersWereHeading(travel: Double, velocity: Double, step: Int) {
        #expect(Swipe.step(travel: travel, velocity: velocity, width: 640) == step)
    }

    @Test func verticalScrollingStaysWithTheLists() {
        var tracker = SwipeTracker()
        _ = tracker.track(dx: 0, dy: 1, phase: .began, momentum: [], time: 0)
        #expect(tracker.track(dx: 3, dy: 20, phase: .changed, momentum: [], time: 0.01) == .ignored)
        #expect(tracker.track(dx: 60, dy: 0, phase: .changed, momentum: [], time: 0.02) == .ignored)
    }

    @Test func aSwipeIgnoresItsOwnMomentum() {
        var tracker = SwipeTracker()
        _ = tracker.track(dx: 1, dy: 0, phase: .began, momentum: [], time: 0)
        #expect(tracker.track(dx: 40, dy: 2, phase: .changed, momentum: [], time: 0.02) == .moved(41))
        guard case .ended(let velocity) = tracker.track(dx: 0, dy: 0, phase: .ended, momentum: [], time: 0.03) else { Issue.record("did not end"); return }
        #expect(velocity > 500)
        #expect(tracker.track(dx: 90, dy: 0, phase: [], momentum: .changed, time: 0.05) == .consumed)
    }

    @Test func oneTurnOfAMouseWheelMovesOnePage() {
        var tracker = SwipeTracker()
        #expect(tracker.track(dx: -3, dy: 0, phase: [], momentum: [], time: 1) == .notch(1))
        #expect(tracker.track(dx: -3, dy: 0, phase: [], momentum: [], time: 1.05) == .consumed)
        #expect(tracker.track(dx: 0, dy: -3, phase: [], momentum: [], time: 2) == .ignored)
    }
}

@MainActor @Suite struct PagingTests {
    @Test func swipingLeftOpensTheNextPageAndTheOtherWayInArabic() {
        let model = IslandModel()
        model.drag(to: -400)
        model.endDrag(velocity: 0)
        #expect(model.tab == .nowPlaying)
        let arabic = IslandModel()
        arabic.isRightToLeft = true
        arabic.drag(to: 400)
        arabic.endDrag(velocity: 0)
        #expect(arabic.tab == .nowPlaying)
    }

    @Test func theFirstPageHasNothingBeforeIt() {
        let model = IslandModel()
        model.drag(to: 600)
        #expect(model.travel < 300 && model.neighbour == nil)
        model.endDrag(velocity: 5000)
        #expect(model.tab == .overview)
    }

    @Test func resizingStaysWithinTheScreen() {
        let screen = CGRect(x: 0, y: 0, width: 900, height: 600)
        #expect(IslandGeometry.clamped(CGSize(width: 5000, height: 5000), in: screen) == CGSize(width: 836, height: 360))
        #expect(IslandGeometry.clamped(.zero, in: screen) == IslandGeometry.minimumSize)
    }

    @Test func playbackPositionStopsAtTheEndAndWhenPaused() {
        var playing = NowPlaying(title: "x", isPlaying: true, duration: 100, elapsed: 90, measuredAt: 1000)
        #expect(playing.position(at: Date(timeIntervalSince1970: 1005)) == 95)
        #expect(playing.position(at: Date(timeIntervalSince1970: 2000)) == 100)
        playing.isPlaying = false
        #expect(playing.position(at: Date(timeIntervalSince1970: 1005)) == 90)
    }

    @Test func aWarningWaitsForTheIslandToCloseThenExplainsItself() {
        let model = IslandModel()
        let notice = Notice(kind: .heat, level: .critical, title: "Hot", value: "94")
        model.expand()
        model.show(notice)
        #expect(model.notice == nil)
        model.collapse()
        #expect(model.notice == notice)
        model.expand()
        #expect(model.tab == .device && model.notice == nil)
    }

    @Test func noticesTakeTurnsAndOldOnesAreDropped() {
        let model = IslandModel(), start = Date(timeIntervalSince1970: 0)
        func task(_ title: String) -> Notice { Notice(kind: .task, level: .normal, title: "Task due", value: "3:00", detail: title) }
        model.show(task("a"), at: start)
        model.show(task("b"), at: start)
        #expect(model.notice == task("a"))
        model.expand()
        #expect(model.tab == .tasks)
        #expect(!model.showWaiting(at: start + 3600))
    }

    @Test func aPrayerTimeWaitsBehindAnOpenIslandWhileItIsStillCurrent() {
        let prayer = Notice(kind: .prayer, level: .normal, title: "Asr", value: "3:00")
        let task = Notice(kind: .task, level: .normal, title: "Task due", value: "3:00")
        func shown(queuedMinutesAgo minutes: Double, _ notices: [Notice]) -> Notice? {
            let model = IslandModel()
            model.expand()
            notices.forEach { model.show($0, at: .now - minutes * 60) }
            model.collapse()
            return model.notice
        }
        #expect(shown(queuedMinutesAgo: 12, [task, prayer]) == prayer)
        #expect(shown(queuedMinutesAgo: 16, [prayer]) == nil)
    }

    @Test func theIslandIsExactlyTheNotchUntilPointedAt() {
        let model = IslandModel(), notch = CGSize(width: 185, height: 33.5)
        model.geometry = IslandGeometry(notchSize: notch)
        #expect(model.geometry.closedSize(side: model.closedSide) == notch)
        model.show(Notice(kind: .heat, level: .critical, title: "Hot", value: "94"))
        let wide = model.geometry.closedSize(side: model.closedSide)
        #expect(wide.width > notch.width && wide.height == notch.height)
    }

    @Test func overAFullScreenAppANoticeDropsBelowTheNotchUntilItEnds() {
        let model = IslandModel(), notch = CGSize(width: 185, height: 33.5)
        model.geometry = IslandGeometry(notchSize: notch)
        let notice = Notice(kind: .prayer, level: .normal, title: "Asr", value: "3:00")
        model.show(notice)
        #expect(model.closedSize.height == notch.height)
        model.expand()
        model.collapse()
        model.isScreenFull = { true }
        model.show(notice)
        #expect(model.closedSize.height == notch.height + IslandGeometry.noticeDrop)
        model.expand()
        model.collapse()
        #expect(model.closedSize.height == notch.height)
    }

    /// A window left at its open size would sit invisibly over the apps below.
    @Test(.enabled(if: !NSScreen.screens.isEmpty)) func theClosedWindowIsOnlyAsBigAsWhatItShows() async throws {
        _ = NSApplication.shared
        let suite = "window-tests"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let island = IslandController(stores: Stores(defaults: defaults, folder: URL.temporaryDirectory.appending(path: suite)))
        defer { island.panel.close() }
        island.settleTime = .zero
        island.start(watching: false)
        var isScreenFull = false
        island.model.isScreenFull = { isScreenFull }
        let rest = island.panel.frame
        func settled(_ change: () -> Void) async -> CGRect {
            change()
            await island.shrink?.value
            return island.panel.frame
        }
        let notice = await settled { island.model.show(Notice(kind: .heat, level: .critical, title: "Hot", value: "94")) }
        #expect(notice.height == rest.height && abs(notice.width - rest.width - IslandGeometry.peekSide * 2) <= 2)
        let open = await settled { island.model.expand() }
        #expect(open.width > notice.width && open.height > rest.height)
        #expect(await settled { island.model.collapse() } == rest)
        isScreenFull = true
        let dropped = await settled { island.model.show(Notice(kind: .heat, level: .critical, title: "Hot", value: "94")) }
        #expect(dropped.width == notice.width && dropped.height == rest.height + IslandGeometry.noticeDrop)
        #expect(await settled { island.model.expand(); island.model.collapse() } == rest)
    }

    @Test func pointingWidensAndTheTopEdgeOpens() async {
        let model = IslandModel()
        model.delays = .none
        model.hoverChanged(true)
        await model.pending?.value
        #expect(model.isPeeking && !model.isExpanded)
        model.topReached(true)
        await model.pending?.value
        #expect(model.isExpanded && !model.isPeeking)
    }

    @Test func aQuickPushToTheEdgeWidensBeforeItOpens() async {
        let model = IslandModel()
        model.delays = .none
        model.topReached(true)
        model.hoverChanged(true)
        await model.pending?.value
        #expect(model.isPeeking && !model.isExpanded)
        await model.pending?.value
        #expect(model.isExpanded)
    }

    @Test func leavingAfterALookClosesItAgain() async {
        let model = IslandModel()
        model.delays = .none
        model.hoverChanged(true)
        await model.pending?.value
        model.hoverChanged(false)
        await model.pending?.value
        #expect(!model.isPeeking && !model.isExpanded && model.closedSide == 0)
    }

    @Test func hiddenPagesAreSkipped() {
        let model = IslandModel()
        model.pages = [.overview, .notes, .appearance]
        model.move(by: 1)
        #expect(model.tab == .notes)
    }
}
