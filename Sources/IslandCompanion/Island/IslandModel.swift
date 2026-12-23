import Observation
import SwiftUI

enum IslandTab: String, Codable, CaseIterable {
    case overview, nowPlaying, brief, tasks, calendar, notes, focus, prayer, tasbeeh, learn, cards, shelf, claude, device, appearance

    static let main = allCases.filter { $0 != .appearance }
}

@MainActor @Observable
final class IslandModel {
    struct Neighbour: Equatable { let tab: IslandTab; let side: Int }
    /// What covers the page until it is answered or the island closes.
    enum Cover { case welcome, add, search }

    struct Delays {
        var peek = Duration.milliseconds(80)
        /// A quick push to the notch always ends at the screen's edge, so staying there is what asks for more.
        var top = Duration.milliseconds(450)
        var unpeek = Duration.milliseconds(200)
        var close = Duration.milliseconds(450)

        static let none = Delays(peek: .zero, top: .zero, unpeek: .zero, close: .zero)
    }

    @ObservationIgnored var delays = Delays()
    private(set) var isExpanded = false
    var geometry = IslandGeometry(notchSize: nil)
    var size = IslandGeometry.defaultSize
    private(set) var tab = IslandTab.overview { didSet { lastPages[tab.place] = tab } }
    @ObservationIgnored private var lastPages: [IslandPlace: IslandTab] = [:]
    private(set) var notice: Notice? { didSet { if notice == nil { dropsNotice = false } } }
    /// Over a full-screen app the band beside the notch is black and out of sight, so a notice drops below the notch.
    private(set) var dropsNotice = false
    @ObservationIgnored var isScreenFull: () -> Bool = { false }
    var pages = IslandTab.allCases
    /// The music site fills the player's page, which needs more room than the user's own size may give.
    private(set) var isBrowsing = false { didSet { if isBrowsing != oldValue, isExpanded { roomChanged?() } } }
    @ObservationIgnored var roomChanged: (() -> Void)?
    /// Pointed at: wider, with more to read, but not open yet.
    private(set) var isPeeking = false
    /// What the user lets the island take beside the notch while nobody points at it.
    private(set) var restSide: CGFloat = 0
    var closedSide: CGFloat { isPeeking || notice != nil ? IslandGeometry.peekSide : restSide }
    var closedDrop: CGFloat { dropsNotice ? IslandGeometry.noticeDrop : 0 }
    var closedSize: CGSize { geometry.closedSize(side: closedSide, drop: closedDrop) }
    /// The list of a place's pages, beside the page.
    static let listWidth: CGFloat = 116
    func list(of place: IslandPlace) -> [IslandTab] { place.hasList ? pages.filter { $0.place == place } : [] }
    /// Pages of one place slide beside their list, which stays. Another place brings its own, so everything moves.
    func slideWidth(to other: IslandTab) -> CGFloat {
        size.width - (other.place == tab.place && tab.place.hasList ? Self.listWidth : 0)
    }
    @ObservationIgnored var willGrow: (() -> Void)?

    /// How far the current page has moved, in screen points, and the page showing beside it.
    private(set) var travel: CGFloat = 0
    private(set) var neighbour: Neighbour?
    /// Counts page changes, so the view can start each slide once the new page is in place.
    private(set) var turns = 0
    @ObservationIgnored var isRightToLeft = false
    @ObservationIgnored var reducesMotion = false
    @ObservationIgnored private var slide = 0

    var isResizing = false { didSet { if !isResizing, !isHovering { scheduleClose() } } }
    private(set) var cover: Cover? { didSet { if cover != .search { query = "" } } }
    var query = ""
    var captured = ""
    private var drafts: [IslandTab: String] = [:]
    var draft: String {
        get { drafts[tab, default: ""] }
        set { drafts[tab] = newValue }
    }

    @ObservationIgnored private var waitingNotices: [(notice: Notice, since: Date)] = []
    @ObservationIgnored private var noticeEnd: Task<Void, Never>?

    @ObservationIgnored var willExpand: (() -> Void)?
    @ObservationIgnored var didCollapse: (() -> Void)?
    @ObservationIgnored var takeKeyboard: (() -> Void)?
    /// Whether typing reaches the island. A draft left from earlier must not hold it open.
    @ObservationIgnored var hasKeyboard: () -> Bool = { true }
    /// macOS is asking the user something for the island, which takes the keyboard and the pointer away for a moment.
    @ObservationIgnored var isWaiting: () -> Bool = { false }
    @ObservationIgnored private var isHovering = false
    @ObservationIgnored private var isAtTop = false
    @ObservationIgnored private(set) var pending: Task<Void, Never>?

    func binding(forDraftOf tab: IslandTab) -> Binding<String> {
        Binding { self.drafts[tab, default: ""] } set: { self.drafts[tab] = $0 }
    }

    func hoverChanged(_ hovering: Bool) {
        isHovering = hovering
        if !hovering { isAtTop = false }
        hovering ? scheduleOpen() : scheduleClose()
    }

    /// Pushing the pointer against the top of the screen opens the island without a click.
    func topReached(_ atTop: Bool) {
        guard isAtTop != atTop else { return }
        isAtTop = atTop
        if atTop, isHovering, !isExpanded { scheduleOpen() }
    }

    private func scheduleOpen() {
        schedule(after: delays.peek) { model in
            guard !model.isExpanded else { return }
            guard !model.isPeeking else { return model.isAtTop ? model.expand() : () }
            model.setPeeking(true)
            guard model.isAtTop else { return }
            model.schedule(after: model.delays.top) { if $0.isAtTop { $0.expand() } }
        }
    }

    func toggle() {
        isExpanded ? collapse() : expand()
    }

    func cover(with cover: Cover) {
        self.cover = cover
        pending?.cancel()
        setExpanded(true)
        if cover != .welcome { takeKeyboard?() }
    }

    /// Opens the page something is about, even one the user keeps out of the lists.
    func expand(to page: IslandTab) {
        pending?.cancel()
        tab = page
        setExpanded(true)
    }

    func browse(_ browsing: Bool = true) {
        cover = nil
        expand(to: .nowPlaying)
        isBrowsing = browsing
        if browsing { takeKeyboard?() }
    }

    /// Opens at Now, or at the notice being shown. Unfinished text brings its page back.
    func expand() {
        pending?.cancel()
        if !isExpanded, draft.isEmpty { tab = .overview }
        setExpanded(true)
    }

    func collapse() {
        pending?.cancel()
        cover = nil
        setPeeking(false)
        setExpanded(false)
    }

    /// Launching passes the keyboard through the island for a moment, which must not end the welcome.
    func keyboardLeft() {
        if cover != .welcome, !isWaiting() { collapse() }
    }

    // MARK: Moving between pages

    /// A place opens where it was left; its name clicked again leads to its first page.
    func open(_ place: IslandPlace) {
        let own = pages.filter { $0.place == place }
        let last = tab.place == place ? nil : lastPages[place].flatMap { own.contains($0) ? $0 : nil }
        if let target = last ?? own.first { open(target) }
    }

    func open(_ target: IslandTab) {
        cover = nil
        guard target != tab else { return }
        let order = pages
        let isForward = (order.firstIndex(of: target) ?? 0) > (order.firstIndex(of: tab) ?? 0)
        change(to: target, side: isForward == isRightToLeft ? -1 : 1)
    }

    func move(by offset: Int) {
        if let target = page(at: offset) { open(target) }
    }

    func canMove(by offset: Int) -> Bool { page(at: offset) != nil }

    func drag(to distance: CGFloat) {
        let side = distance > 0 ? -1 : 1
        if let target = page(at: offset(forSide: side)) {
            neighbour = Neighbour(tab: target, side: side)
            let width = slideWidth(to: target)
            travel = min(max(distance, -width), width)
        } else {
            neighbour = nil
            travel = Swipe.rubberBand(distance, width: size.width)
        }
    }

    func endDrag(velocity: CGFloat) {
        let step = Swipe.step(travel: travel, velocity: velocity, width: neighbour.map { slideWidth(to: $0.tab) } ?? size.width)
        if step != 0, let target = page(at: offset(forSide: -step)) {
            change(to: target, side: -step)
        } else {
            settle()
        }
    }

    private func offset(forSide side: Int) -> Int { isRightToLeft ? -side : side }

    private func page(at offset: Int) -> IslandTab? {
        let order = pages
        guard let index = order.firstIndex(of: tab), order.indices.contains(index + offset) else { return nil }
        return order[index + offset]
    }

    // The new page takes over at the exact spot it was showing, then both slide the rest of the way.
    private func change(to target: IslandTab, side: Int) {
        isBrowsing = false
        neighbour = Neighbour(tab: tab, side: -side)
        travel += CGFloat(side) * slideWidth(to: target)
        tab = target
        turns += 1
        if !isExpanded { (travel, neighbour) = (0, nil) }
    }

    func settle() {
        slide += 1
        let current = slide
        withAnimation(reducesMotion ? nil : .spring(duration: 0.36, bounce: 0)) {
            travel = 0
        } completion: {
            if self.slide == current, self.travel == 0 { self.neighbour = nil }
        }
    }

    // MARK: Opening and closing

    // Unfinished text, a site in use and resizing keep the island open when the pointer leaves.
    private func scheduleClose() {
        schedule(after: isExpanded ? delays.close : delays.unpeek) { model in
            guard model.isExpanded else { return model.setPeeking(false) }
            guard !model.isHovering, !model.isResizing, !model.isWaiting(), model.cover == nil, (model.draft.isEmpty && !model.isBrowsing) || !model.hasKeyboard() else { return }
            model.collapse()
        }
    }

    private func schedule(after delay: Duration, _ action: @escaping @MainActor (IslandModel) -> Void) {
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.pause(for: delay)
            guard !Task.isCancelled, let self else { return }
            action(self)
        }
    }

    private func setExpanded(_ expanded: Bool) {
        guard isExpanded != expanded else { return }
        if expanded {
            // Reaching for a notice opens the page it is about.
            if let page = notice?.tab { tab = page }
            (travel, neighbour) = (0, nil)
            willExpand?()
            isPeeking = false
        }
        isExpanded = expanded
        if !expanded { isBrowsing = false }
        endNotice()
        if !expanded { didCollapse?() }
        if !expanded { showWaiting(at: .now) }
    }

    // MARK: Beside the closed notch

    private var isPlain: Bool { !isExpanded && !isPeeking && notice == nil }

    private func setPeeking(_ peeking: Bool) {
        guard isPeeking != peeking else { return }
        if peeking, isPlain { willGrow?() }
        isPeeking = peeking
        if !peeking, isPlain { didCollapse?() }
    }

    func setRestSide(_ side: CGFloat) {
        guard restSide != side else { return }
        if isPlain, side > restSide { willGrow?() }
        restSide = side
        if isPlain { didCollapse?() }
    }

    /// Notices take turns, and wait while the island is open.
    func show(_ new: Notice, at now: Date = .now) {
        guard !isExpanded, notice == nil else {
            waitingNotices.removeAll { $0.notice.id == new.id }
            return waitingNotices.append((new, now))
        }
        dropsNotice = isScreenFull()
        willGrow?()
        notice = new
        noticeEnd = Task { [weak self] in
            try? await Task.pause(for: new.time)
            guard !Task.isCancelled, let self, !self.isExpanded else { return }
            self.notice = nil
            if !self.showWaiting(at: .now) { self.didCollapse?() }
        }
    }

    @discardableResult
    func showWaiting(at now: Date) -> Bool {
        waitingNotices.removeAll { now.timeIntervalSince($0.since) > $0.notice.waitingLimit }
        guard !waitingNotices.isEmpty else { return false }
        show(waitingNotices.removeFirst().notice, at: now)
        return true
    }

    private func endNotice() {
        noticeEnd?.cancel()
        notice = nil
    }
}
