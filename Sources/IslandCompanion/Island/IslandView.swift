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
    private static let flare: CGFloat = 7
    /// Names, lists and pages all start on this line, one gutter in from the visible side.
    static let sideInset = Theme.gutter + flare

    private var size: CGSize { model.isExpanded ? model.size : model.closedSize }
    private var isResting: Bool { !model.isExpanded && model.closedSide == 0 }
    private var shape: IslandShape {
        if model.isExpanded { return IslandShape(flare: Self.flare, corner: Theme.outerCorner) }
        return IslandShape(flare: isResting ? 0 : 6, corner: model.dropsNotice ? Theme.innerCorner : 10)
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
                NoticeView(notice: notice, notchSize: model.geometry.notchSize, dropsBelow: model.dropsNotice) { model.expand() }
                    .frame(width: size.width, height: size.height)
                    .transition(contentTransition)
            } else if !isResting {
                ClosedView(
                    center: stores.live, player: stores.player, timers: stores.timers, isPeeking: model.isPeeking, notchWidth: model.geometry.notchSize.width,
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
        .dropDestination(for: URL.self) { urls, _ in
            stores.shelf.add(urls)
            return urls.contains(where: \.isFileURL)
        } isTargeted: { isTargeted in
            // The pointer sends no hover events while it drags something.
            if isTargeted, !model.isExpanded { model.expand(to: .shelf) }
            model.hoverChanged(isTargeted)
        }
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
        .animation(morph, value: model.closedDrop)
        .onChange(of: stores.live.near.map(\.source), initial: true) { old, new in stores.live.arrived(new, since: old) }
        .onChange(of: stores.live.restSide, initial: true) { _, side in
            // This runs during layout, and the window can only be resized after it.
            Task { model.setRestSide(side) }
        }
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
            Pager(model: model, layoutDirection: Self.layoutDirection) { tab in
                page(tab)
                    .padding(EdgeInsets(top: 8, leading: tab.place.hasList ? 12 : Self.sideInset, bottom: Theme.gutter, trailing: Self.sideInset))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } list: { pageList($0) }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(mouseDrag, isEnabled: !model.isBrowsing)
            .opacity(model.cover == nil ? 1 : 0)
            .allowsHitTesting(model.cover == nil)
            .accessibilityHidden(model.cover != nil)
            .overlay {
                Group {
                    switch model.cover {
                    case .welcome: WelcomeView { model.open(.overview) }
                    case .add: QuickAddView(stores: stores, text: $model.captured, close: model.collapse)
                    case .search: SearchView(stores: stores, model: model)
                    case nil: EmptyView()
                    }
                }
                .padding(EdgeInsets(top: 8, leading: Self.sideInset, bottom: Theme.gutter, trailing: Self.sideInset))
            }
        }
        .overlay { if !model.isBrowsing { ResizeHandles(size: model.size, isPointedAt: isHovering, resize: resize) } }
    }

    @ViewBuilder private func page(_ tab: IslandTab) -> some View {
        switch tab {
        case .overview: NowView(stores: stores, open: model.open)
        case .brief: BriefView(stores: stores, open: model.open)
        case .tasks: TasksView(agenda: stores.agenda, pins: stores.pins, draft: model.binding(forDraftOf: tab))
        case .calendar: CalendarView(agenda: stores.agenda, pins: stores.pins)
        case .notes: NotesView(store: stores.notes, pins: stores.pins, draft: model.binding(forDraftOf: tab))
        case .nowPlaying: 
            NowPlayingView(store: stores.player, volume: stores.volume, browser: stores.music, isBrowsing: model.isBrowsing, browse: model.browse) {
                SettingsWindow.show(stores, page: .everyday)
            }
        case .prayer: PrayerView(store: stores.prayer) { SettingsWindow.show(stores, page: .prayer) }
        case .tasbeeh: TasbeehView(store: stores.tasbeeh)
        case .learn: LearnView(stores: stores, draft: model.binding(forDraftOf: tab)) { SettingsWindow.show(stores, page: .assistants) }
        case .cards: FlashcardsView(store: stores.cards, draft: model.binding(forDraftOf: tab))
        case .focus: FocusView(stores: stores, draft: model.binding(forDraftOf: tab), cardDraft: model.binding(forDraftOf: .cards))
        case .shelf: ShelfView(shelf: stores.shelf, clipboard: stores.clipboard, search: model.binding(forDraftOf: tab))
        case .claude:
            ClaudeView(sessions: stores.sessions, ask: stores.ask, isConnected: stores.connector.isOn, draft: model.binding(forDraftOf: tab)) {
                SettingsWindow.show(stores, page: .assistants)
            }
        case .device: DeviceView(store: stores.device)
        case .appearance: AppearanceView(store: stores.appearance, resize: { resize(.set($0)) }) { SettingsWindow.show(stores) }
        }
    }

    private var mouseDrag: some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { model.drag(to: $0.translation.width) }
            .onEnded { model.endDrag(velocity: $0.velocity.width) }
    }

    /// Two names on each side of the notch, then search.
    private var topBar: some View {
        let places = IslandPlace.allCases.filter { place in model.pages.contains { $0.place == place } }
        return HStack(spacing: 0) {
            HStack(spacing: 2) { ForEach(places.prefix(2), id: \.self, content: placeButton) }
                .frame(maxWidth: .infinity, alignment: .leading)
            Color.clear.frame(width: model.geometry.notchSize.width)
            HStack(spacing: 2) {
                ForEach(places.dropFirst(2), id: \.self, content: placeButton)
                IconButton(title: "Search or add", symbol: "magnifyingglass", isSelected: model.cover == .search) {
                    model.cover == .search ? model.open(model.tab) : model.cover(with: .search)
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, Self.sideInset)
        .animation(selectionMotion, value: model.tab.place)
    }

    private func placeButton(_ place: IslandPlace) -> some View {
        let isSelected = model.cover == nil && model.tab.place == place
        return Button { model.cover == nil || model.tab.place != place ? model.open(place) : model.open(model.tab) } label: {
            Text(verbatim: place.title)
                .font(.system(size: 12.5, weight: .semibold))
                .lineLimit(1).minimumScaleFactor(0.8)
                .foregroundStyle(isSelected ? .white : Theme.secondaryText)
                .padding(.horizontal, 11).frame(height: 24)
                .background { if isSelected { selection.matchedGeometryEffect(id: "place", in: tabs) } }
        }
        .buttonStyle(PressableStyle(pressedScale: 0.94))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func pageList(_ place: IslandPlace) -> some View {
        ScrollView {
            VStack(spacing: 0) { ForEach(model.list(of: place), id: \.self, content: pageButton) }
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize)
        .padding(.top, 7).padding(.bottom, 15).padding(.leading, Self.sideInset)
        .frame(width: IslandModel.listWidth)
        .animation(selectionMotion, value: model.tab)
    }

    private func pageButton(_ tab: IslandTab) -> some View {
        let isSelected = model.tab == tab
        return Button { model.open(tab) } label: {
            HStack(spacing: 6) {
                Image(systemName: tab.symbol).symbolVariant(isSelected ? .fill : .none).font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(isSelected ? stores.appearance.accent.color : Theme.secondaryText).frame(width: 15)
                Text(verbatim: tab.shortTitle).font(.system(size: 11.5, weight: .medium)).lineLimit(1).minimumScaleFactor(0.75)
                    .foregroundStyle(isSelected ? .white : Theme.secondaryText)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6).frame(height: 24)
            .background { if isSelected { selection.matchedGeometryEffect(id: tab.place, in: tabs) } }
        }
        .buttonStyle(PressableStyle(pressedScale: 0.96))
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var selection: some View {
        Capsule().fill(.white.opacity(0.13))
            .overlay { Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.3), .clear], startPoint: .top, endPoint: .bottom), lineWidth: 0.75) }
    }

    private var selectionMotion: Animation? { reduceMotion ? nil : .spring(duration: 0.32, bounce: 0) }
}

extension IslandTab {
    var symbol: String {
        switch self {
        case .prayer: "moon.stars"
        case .tasbeeh: "circle.hexagonpath"
        case .focus: "timer"
        case .shelf: "tray"
        case .claude: "sparkles"
        case .learn: "lightbulb"
        case .cards: "rectangle.on.rectangle.angled"
        case .device: "cpu"
        case .appearance: "paintpalette"
        case .overview: "square.grid.2x2"
        case .brief: "sun.horizon"
        case .tasks: "checkmark.circle"
        case .calendar: "calendar"
        case .notes: "note.text"
        case .nowPlaying: "play.circle"
        }
    }

    var title: String {
        switch self {
        case .prayer: String(localized: "Prayer times")
        case .tasbeeh: String(localized: "Tasbeeh")
        case .focus: String(localized: "Focus and timers")
        case .shelf: String(localized: "Files and clipboard")
        case .claude: String(localized: "Claude")
        case .learn: String(localized: "Learn")
        case .cards: String(localized: "Flashcards")
        case .device: String(localized: "This Mac")
        case .appearance: String(localized: "Appearance")
        case .overview: String(localized: "Now")
        case .brief: String(localized: "Your day")
        case .tasks: String(localized: "Tasks")
        case .calendar: String(localized: "Calendar")
        case .notes: String(localized: "Notes")
        case .nowPlaying: String(localized: "Now playing")
        }
    }
}
