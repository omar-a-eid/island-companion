import AppKit
import KeyboardShortcuts
import SwiftUI

@MainActor
final class IslandController {
    private static let closedSwipe: CGFloat = 24

    let model = IslandModel()
    let stores: Stores
    let panel = IslandPanel()
    var settleTime = Duration.milliseconds(550)
    private(set) var shrink: Task<Void, Never>?
    private var input: Any?
    private var swipe = SwipeTracker()
    private lazy var watcher = DeviceWatcher { [weak self] notice in
        guard let self, self.stores.live.preferences.showsDeviceWarnings else { return }
        self.model.show(notice)
    }

    init(stores: Stores = Stores()) { self.stores = stores }

    func start(watching: Bool = true) {
        let host = IslandHostingView(rootView: IslandView(model: model, stores: stores, resize: resize))
        host.sizingOptions = []
        panel.contentView = host
        model.isRightToLeft = IslandView.layoutDirection == .rightToLeft
        model.willExpand = { [weak self] in
            self?.panel.takesKeyboard = true
            self?.stores.refresh()
            self?.growWindow()
        }
        model.willGrow = { [weak self] in
            guard let self else { return }
            self.growWindow(to: self.model.geometry.closedSize(side: IslandGeometry.peekSide, drop: self.model.closedDrop))
            self.fitWindowOnceSettled()
        }
        model.hasKeyboard = { [weak panel] in panel?.isKeyWindow == true }
        model.isWaiting = { [stores] in stores.music.lookup != nil }
        model.isScreenFull = { [weak self] in self?.screen.map(FullScreenApp.covers) ?? false }
        model.takeKeyboard = { [weak panel] in panel?.makeKey() }
        model.roomChanged = { [weak self] in self?.place(expanded: true) }
        stores.player.openOwnPlayer = { [weak model] in model?.browse() }
        model.didCollapse = { [weak self] in
            self?.stores.music.endLookup()
            self?.shrinkWindow()
        }
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self.map { $0.place(expanded: $0.model.isExpanded) } }
        }
        // Clicking another app ends an unfinished draft's hold on the screen.
        NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: panel, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.keyboardLeft() }
        }
        input = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel, .otherMouseDown]) { [weak self] event in
            nonisolated(unsafe) let event = event
            let isHandled = MainActor.assumeIsolated { self?.handle(event) ?? false }
            return isHandled ? nil : event
        }
        stores.agenda.start()
        if watching {
            watcher.start()
            stores.player.start()
            stores.live.extraNotice = { [stores] in stores.morningNotice(at: $0) ?? stores.learn.notice(at: $0) }
            stores.live.start { [weak self] in self?.remind($0) }
            stores.clipboard.start()
            Bridge.updateLink()
            stores.sessions.show = { [model, stores] in if !stores.live.preferences.mutedReminders.contains(.claude) { model.show($0) } }
            stores.openConnector()
            KeyboardShortcuts.onKeyDown(for: .quickAdd) { [weak self] in self?.quickAdd() }
            stores.timers.start { [weak self] in self?.remind($0) }
        }
        place(expanded: false)
        panel.orderFrontRegardless()
        if watching { welcome() }
    }

    /// The first time the island introduces itself; after that it only greets.
    private func welcome() {
        if stores.greeter.isFirstTime() { model.cover(with: .welcome) } else { model.show(Greeter.notice(at: .now)) }
    }

    private func remind(_ notice: Notice) {
        notice.sound.flatMap { NSSound(named: NSSound.Name($0)) }?.play()
        model.show(notice)
    }

    func quickAdd() {
        model.cover(with: .add)
    }

    private func handle(_ event: NSEvent) -> Bool {
        guard event.window === panel else { return false }
        guard model.isExpanded else { return handleClosed(event) }
        // The site has its own sideways lists and its own way back.
        guard !model.isBrowsing else { return false }
        guard event.type == .scrollWheel else {
            // The side buttons: 3 is back, 4 is forward.
            guard (3...4).contains(event.buttonNumber) else { return false }
            model.move(by: event.buttonNumber == 4 ? 1 : -1)
            return true
        }
        switch swipe.track(event) {
        case .ignored: return false
        case .consumed: break
        case .moved(let distance): model.drag(to: distance)
        case .ended(let velocity): model.endDrag(velocity: velocity)
        case .notch(let direction): model.move(by: model.isRightToLeft ? -direction : direction)
        }
        return true
    }

    /// On the closed island one swipe, or one turn of a mouse wheel either way, changes what it shows.
    private func handleClosed(_ event: NSEvent) -> Bool {
        guard model.isPeeking else { return false }
        guard event.type == .scrollWheel else {
            guard (3...4).contains(event.buttonNumber) else { return false }
            stores.live.move(by: event.buttonNumber == 4 ? 1 : -1)
            return true
        }
        let isWheel = event.phase == [] && event.momentumPhase == []
        let result = isWheel && event.scrollingDeltaX == 0
            ? swipe.track(dx: event.scrollingDeltaY, dy: 0, phase: [], momentum: [], time: event.timestamp) : swipe.track(event)
        let direction = model.isRightToLeft ? -1 : 1
        switch result {
        case .ended(let velocity) where abs(swipe.distance.width + velocity * 0.1) > Self.closedSwipe:
            stores.live.move(by: swipe.distance.width < 0 ? direction : -direction)
        case .notch(let step): stores.live.move(by: step * direction)
        default: break
        }
        return true
    }

    private var screen: NSScreen? { NSScreen.screens.first { $0.notchSize != nil } ?? NSScreen.screens.first }

    private func place(expanded: Bool, room: CGSize? = nil) {
        guard let screen else { return }
        model.geometry = IslandGeometry(notchSize: screen.notchSize)
        if !model.isResizing {
            let own = stores.appearance.islandSize, least = model.isBrowsing ? IslandGeometry.browsingSize : .zero
            model.size = IslandGeometry.clamped(CGSize(width: max(own.width, least.width), height: max(own.height, least.height)), in: screen.frame)
        }
        panel.setFrame(model.geometry.frame(for: expanded ? room ?? model.size : nil, side: model.closedSide, drop: model.closedDrop, in: screen.frame), display: true)
    }

    // The window takes its largest size once, so it stays still under the pointer while the island follows it.
    private func resize(_ change: ResizeChange) {
        guard let screen else { return }
        switch change {
        case .to(let size):
            if !model.isResizing {
                model.isResizing = true
                place(expanded: true, room: IslandGeometry.clamped(IslandGeometry.maximumSize, in: screen.frame))
            }
            model.size = IslandGeometry.clamped(size, in: screen.frame)
        case .ended:
            stores.appearance.islandSize = model.size
            model.isResizing = false
            place(expanded: model.isExpanded)
        case .set(let size):
            stores.appearance.islandSize = size
            place(expanded: model.isExpanded)
        }
    }

    // The window is larger than the island only while it is open or moving, so it never blocks clicks at rest.
    // It grows before the state changes: in one step, SwiftUI would animate the island sideways.
    private func growWindow(to room: CGSize? = nil) {
        shrink?.cancel()
        model.reducesMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        place(expanded: true, room: room)
        panel.layoutIfNeeded()
    }

    private func shrinkWindow() {
        // Only leaving the screen hands the keyboard back to the app underneath.
        if panel.isKeyWindow {
            panel.orderOut(nil)
            panel.orderFrontRegardless()
        }
        panel.takesKeyboard = false
        fitWindowOnceSettled()
    }

    private func fitWindowOnceSettled() {
        shrink?.cancel()
        shrink = Task { [weak self, settleTime] in
            try? await Task.pause(for: settleTime)
            if !Task.isCancelled { self?.place(expanded: false) }
        }
    }
}

/// Turns scroll events into a horizontal swipe, leaving vertical ones for the lists.
struct SwipeTracker {
    enum Result: Equatable { case ignored, consumed, moved(CGFloat), ended(velocity: CGFloat), notch(Int) }

    private enum Axis { case undecided, horizontal, vertical }
    private static let decision: CGFloat = 4
    private static let wheelPause: TimeInterval = 0.3

    private var axis = Axis.vertical
    private(set) var distance = CGSize.zero
    private var velocity: CGFloat = 0
    private var lastTime: TimeInterval = 0
    private var lastNotch: TimeInterval = -1

    mutating func track(_ event: NSEvent) -> Result {
        track(dx: event.scrollingDeltaX, dy: event.scrollingDeltaY, phase: event.phase, momentum: event.momentumPhase, time: event.timestamp)
    }

    mutating func track(dx: CGFloat, dy: CGFloat, phase: NSEvent.Phase, momentum: NSEvent.Phase, time: TimeInterval) -> Result {
        // The coasting after the fingers lift is already part of where the swipe landed.
        if momentum != [] { return axis == .horizontal ? .consumed : .ignored }
        if phase == [] { return wheel(dx: dx, dy: dy, time: time) }
        if phase.contains(.began) || phase.contains(.mayBegin) { (axis, distance, velocity, lastTime) = (.undecided, .zero, 0, time) }

        distance.width += dx
        distance.height += dy
        if axis == .undecided, max(abs(distance.width), abs(distance.height)) >= Self.decision {
            axis = abs(distance.width) > abs(distance.height) ? .horizontal : .vertical
        }
        if phase.contains(.ended) || phase.contains(.cancelled) {
            return axis == .horizontal ? .ended(velocity: phase.contains(.cancelled) || time - lastTime > 0.1 ? 0 : velocity) : .ignored
        }
        if time > lastTime { velocity = velocity * 0.4 + dx / (time - lastTime) * 0.6 }
        lastTime = time
        return axis == .horizontal ? .moved(distance.width) : axis == .undecided ? .consumed : .ignored
    }

    /// A mouse wheel tilted sideways, or turned with Shift held.
    private mutating func wheel(dx: CGFloat, dy: CGFloat, time: TimeInterval) -> Result {
        guard abs(dx) > abs(dy) else { return .ignored }
        guard time - lastNotch > Self.wheelPause else { return .consumed }
        lastNotch = time
        return .notch(dx < 0 ? 1 : -1)
    }
}
