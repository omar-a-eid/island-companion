import SwiftUI

struct IslandView: View {
    @Bindable var model: IslandModel
    let stores: Stores
    let resize: (ResizeChange) -> Void
    @Namespace private var tabs
    @State private var isHovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private static let topEdge: CGFloat = 1.5

    private var size: CGSize { model.isExpanded ? model.size : model.geometry.closedSize(side: model.closedSide) }
    private var isResting: Bool { !model.isExpanded && model.closedSide == 0 }
    private var shape: IslandShape {
        model.isExpanded ? IslandShape(flare: 7, corner: Theme.outerCorner) : IslandShape(flare: isResting ? 0 : 6, corner: 10)
    }
    private var morph: Animation {
        reduceMotion ? .easeOut(duration: 0.15) : !isResting ? Theme.open : Theme.close
    }

    var body: some View {
        ZStack(alignment: .top) {
            IslandSurface(
                shape: shape, isGlass: model.isExpanded && stores.appearance.surface == .glass && !reduceTransparency,
                notchSize: model.geometry.notchSize,
                backdrop: model.isExpanded && model.tab == .nowPlaying ? stores.player.artwork : nil)
            if model.isExpanded {
                expanded
                    .frame(width: model.size.width, height: model.size.height)
                    .transition(contentTransition)
            } else if let notice = model.notice {
                NoticeView(notice: notice, notchWidth: model.geometry.notchSize.width) { model.expand() }
                    .frame(width: size.width, height: size.height)
                    .transition(contentTransition)
            } else if !isResting {
                ClosedView(
                    center: stores.live, player: stores.player, isPeeking: model.isPeeking, notchWidth: model.geometry.notchSize.width,
                    open: { page in page.map(model.expand(to:)) ?? model.expand() })
                    .frame(width: size.width, height: size.height)
                    .transition(contentTransition)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        .clipShape(shape)
        .overlay { edge }
        .shadow(color: .black.opacity(model.isExpanded ? 0.45 : 0), radius: 16, y: 6)
        .contentShape(shape)
        .onHover { hovering in
            isHovering = hovering
            model.hoverChanged(hovering)
        }
        .onContinuousHover(coordinateSpace: .local) { phase in
            if case .active(let point) = phase { model.topReached(point.y <= Self.topEdge) }
        }
        .animation(morph, value: model.isExpanded)
        .animation(morph, value: model.notice)
        .animation(morph, value: model.closedSide)
        .onChange(of: stores.live.near.map(\.source), initial: true) { old, new in stores.live.arrived(new, since: old) }
        .onChange(of: stores.live.restSide, initial: true) { _, side in model.setRestSide(side) }
        .onChange(of: stores.appearance.hiddenPages, initial: true) { _, hidden in model.pages = IslandTab.allCases.filter { !hidden.contains($0) } }
        .onChange(of: model.notice) { _, notice in
            if let notice { AccessibilityNotification.Announcement([notice.title, notice.value, notice.detail ?? ""].joined(separator: ", ")).post() }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .environment(\.accent, stores.appearance.accent.color)
        .environment(\.layoutDirection, Self.layoutDirection)
        .onExitCommand(perform: model.collapse)
    }

    static let layoutDirection: LayoutDirection = {
        let language = Locale.Language(identifier: Bundle.main.preferredLocalizations.first ?? "en")
        return language.characterDirection == .rightToLeft ? .rightToLeft : .leftToRight
    }()

    private var contentTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        let focus = AnyTransition(.blurReplace).combined(with: .scale(scale: 0.85, anchor: .top))
        return .asymmetric(
            insertion: focus.animation(.spring(duration: 0.4, bounce: 0).delay(0.06)),
            removal: focus.animation(.easeOut(duration: 0.14)))
    }

    // Brightest at the bottom, invisible where the surface meets the notch.
    private var edge: some View {
        shape.stroke(
            LinearGradient(colors: [.clear, .white.opacity(contrast == .increased ? 0.7 : 0.3)], startPoint: .top, endPoint: .bottom),
            lineWidth: 1)
        .opacity(model.isExpanded ? 1 : 0)
        .allowsHitTesting(false)
    }

    private var expanded: some View {
        VStack(spacing: 0) {
            topBar.frame(height: model.geometry.notchSize.height)
            Pager(model: model, width: model.size.width) { tab in
                page(tab)
                    .padding(EdgeInsets(top: 8, leading: Theme.gutter + 7, bottom: Theme.gutter, trailing: Theme.gutter + 7))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .environment(\.layoutDirection, Self.layoutDirection)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(mouseDrag)
            .overlay { arrows }
        }
        .overlay { ResizeHandles(size: model.size, resize: resize) }
    }

    @ViewBuilder private func page(_ tab: IslandTab) -> some View {
        switch tab {
        case .overview: OverviewView(stores: stores, open: model.open)
        case .tasks: TasksView(agenda: stores.agenda, draft: model.binding(forDraftOf: tab))
        case .calendar: CalendarView(agenda: stores.agenda)
        case .notes: NotesView(store: stores.notes, draft: model.binding(forDraftOf: tab))
        case .nowPlaying: NowPlayingView(store: stores.player, volume: stores.volume)
        case .prayer: PrayerView(store: stores.prayer) { SettingsWindow.show(stores, page: .prayer) }
        case .tasbeeh: TasbeehView(store: stores.tasbeeh)
        case .device: DeviceView(store: stores.device)
        case .appearance: AppearanceView(store: stores.appearance) { SettingsWindow.show(stores) }
        }
    }

    private var mouseDrag: some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { model.drag(to: $0.translation.width) }
            .onEnded { model.endDrag(velocity: $0.velocity.width) }
    }

    private var arrows: some View {
        HStack {
            arrow(-1, "chevron.backward", "Previous page")
            Spacer()
            arrow(1, "chevron.forward", "Next page")
        }
        .padding(.horizontal, 2)
        .opacity(isHovering ? 1 : 0)
        .animation(.easeOut(duration: 0.15), value: isHovering)
    }

    @ViewBuilder private func arrow(_ offset: Int, _ symbol: String, _ title: LocalizedStringKey) -> some View {
        if model.canMove(by: offset) {
            Button { model.move(by: offset) } label: {
                Image(systemName: symbol).font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.secondaryText).frame(width: 20, height: 56)
            }
            .buttonStyle(PressableStyle(pressedScale: 0.85))
            .help(title)
            .accessibilityLabel(title)
        }
    }

    private var shownTabs: [IslandTab] { model.pages.filter { $0 != .appearance } }

    private var topBar: some View {
        let ear = (model.size.width - model.geometry.notchSize.width) / 2 - 24
        return HStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(shownTabs, id: \.self) { tabButton($0, width: min(ear / CGFloat(shownTabs.count), 34)) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Color.clear.frame(width: model.geometry.notchSize.width)
            HStack(spacing: 6) {
                if model.tab == .overview {
                    ViewThatFits(in: .horizontal) {
                        DeviceSummary(store: stores.device)
                        Color.clear.frame(width: 0, height: 0)
                    }
                }
                if model.tab == .tasbeeh {
                    Text("Today \(stores.tasbeeh.todayTotal)").monospacedDigit().foregroundStyle(Theme.secondaryText)
                }
                tabButton(.appearance, width: 32)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.system(size: 12, weight: .semibold, design: .rounded))
        .padding(.horizontal, 24)
        .animation(reduceMotion ? nil : .spring(duration: 0.32, bounce: 0), value: model.tab)
    }

    private func tabButton(_ tab: IslandTab, width: CGFloat) -> some View {
        let isSelected = model.tab == tab
        return Button { model.open(tab) } label: {
            Image(systemName: tab.symbol)
                .symbolVariant(isSelected ? .fill : .none)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isSelected ? stores.appearance.accent.color : Theme.secondaryText)
                .frame(width: width, height: 25)
                .background {
                    if isSelected {
                        Capsule().fill(.white.opacity(0.13))
                            .overlay { Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.3), .clear], startPoint: .top, endPoint: .bottom), lineWidth: 0.75) }
                            .matchedGeometryEffect(id: "selection", in: tabs)
                    }
                }
        }
        .buttonStyle(PressableStyle(pressedScale: 0.9))
        .help(tab.title)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

extension IslandTab {
    var symbol: String {
        switch self {
        case .prayer: "moon.stars"
        case .tasbeeh: "circle.hexagonpath"
        case .device: "cpu"
        case .appearance: "paintpalette"
        case .overview: "square.grid.2x2"
        case .tasks: "checkmark.circle"
        case .calendar: "calendar"
        case .notes: "note.text"
        case .nowPlaying: "play.circle"
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .prayer: "Prayer times"
        case .tasbeeh: "Tasbeeh"
        case .device: "This Mac"
        case .appearance: "Appearance"
        case .overview: "Overview"
        case .tasks: "Tasks"
        case .calendar: "Calendar"
        case .notes: "Notes"
        case .nowPlaying: "Now playing"
        }
    }
}
