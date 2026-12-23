import SwiftUI

/// What matters at this moment, most urgent first, then what comes next today.
struct ComingUp: View {
    let stores: Stores
    let activities: [LiveActivity]
    let now: Date
    let height: CGFloat
    /// The tasks have a card of their own beside the list.
    let showsTasksElsewhere: Bool
    let open: (IslandTab) -> Void
    @Environment(\.accent) private var accent

    private static let rowHeight: CGFloat = 36
    private static let gap: CGFloat = 4
    private static let headerHeight: CGFloat = 20

    /// A connection still missing, offered where there is room for it.
    private enum Setup: CaseIterable { case tasks, calendar, city, learn }

    var body: some View {
        let room = max(Int((height - Self.headerHeight) / (Self.rowHeight + Self.gap)), 1)
        let pins = stores.pins.visible(tasks: stores.agenda.tasks, notes: stores.notes.notes, at: now)
        let activities = activities.filter { $0.source != .pin && !(showsTasksElsewhere && $0.source == .task) && !isPinned($0, in: pins) }
        let tip = stores.appearance.hiddenPages.contains(.learn) ? nil : stores.learn.current
        // Pins lead, but never push what is urgent out of sight.
        let leading = pins.prefix(max(room - min(activities.count, 1), 1)), rest = pins.dropFirst(leading.count)
        let setup = missing.prefix(max(room - activities.count - pins.count, 0))
        VStack(spacing: Self.gap) {
            header.frame(height: Self.headerHeight - Self.gap)
            if activities.isEmpty, setup.isEmpty, pins.isEmpty, tip == nil {
                EmptyMessage(text: "Nothing coming up. Enjoy the quiet.")
            } else {
                ScrollView {
                    VStack(spacing: Self.gap) {
                        ForEach(leading, content: pinRow)
                        ForEach(Array(activities.enumerated()), id: \.element.id) { index, activity in row(activity, isFirst: index == 0 && pins.isEmpty) }
                        ForEach(rest, content: pinRow)
                        if let tip { frame(symbol: IslandTab.learn.symbol, title: tip.title, detail: stores.learn.name(of: tip.topic), isRaised: false, page: .learn) {} }
                        ForEach(Array(setup), id: \.self, content: setupRow)
                    }
                }
                .scrollIndicators(.never)
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var header: some View {
        HStack(spacing: 6) {
            Text(now, format: .dateTime.weekday(.wide).day().month(.abbreviated)).foregroundStyle(.white)
            if stores.prayer.settings.place != nil { Text(verbatim: HijriDate.string(from: now)).foregroundStyle(Theme.secondaryText) }
            Spacer(minLength: 0)
            if let weather = stores.weather.weather(at: stores.prayer.settings.place, now: now) {
                Label { Text(verbatim: Weather.format(weather.temperature)) } icon: { Image(systemName: weather.symbol).symbolRenderingMode(.multicolor) }
                    .labelStyle(.titleAndIcon).fixedSize()
            }
        }
        .font(.system(size: 11, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, 4)
    }

    private func row(_ activity: LiveActivity, isFirst: Bool) -> some View {
        frame(symbol: activity.source == .music ? nil : activity.symbol, title: title(activity), detail: detail(activity), isRaised: isFirst, page: activity.source.tab) {
            action(activity)
        }
    }

    private func pinRow(_ pin: Pin) -> some View {
        let task = pin.kind == .task ? stores.agenda.tasks.first { $0.id == pin.item } : nil
        let event = pin.kind == .event ? stores.agenda.events.first { $0.id == pin.item } : nil
        let detail = task?.due.map { DayTime.label($0, isAllDay: task?.isAllDay == true) } ?? event.map { DayTime.label($0.start, isAllDay: $0.isAllDay) }
        return HStack(spacing: 8) {
            if let task { TaskCheck(task: task, agenda: stores.agenda).frame(width: 24) } else { symbol(pin.kind.symbol) }
            Button { show(pin) } label: { words(pin.title, detail) }.buttonStyle(PressableStyle())
                .help(pin.kind == .text ? "Copy" : pin.kind == .note ? "Open in Notes" : "")
            if let url = event?.joinURL { JoinButton(url: url).fixedSize() }
            PinButton(pin: pin, pins: stores.pins)
        }
        .padding(.horizontal, 8).frame(height: Self.rowHeight).pane(radius: 11, isRaised: true)
    }

    private func isPinned(_ activity: LiveActivity, in pins: [Pin]) -> Bool {
        pins.contains { $0.item == activity.item && ($0.kind == .task && activity.source == .task || $0.kind == .event && activity.source == .event) }
    }

    private func show(_ pin: Pin) {
        switch pin.kind {
        case .task: open(.tasks)
        case .event: open(.calendar)
        case .note: Task { await stores.notes.show(id: pin.item) }
        case .text:
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(pin.title, forType: .string)
        }
    }

    private func title(_ activity: LiveActivity) -> String { activity.source == .music ? stores.player.current?.title ?? "" : activity.title }

    private func detail(_ activity: LiveActivity) -> String? {
        if activity.source == .music { return stores.player.current?.artist }
        if let session = activity.session { return session.status }
        guard let date = activity.date else { return nil }
        let clock = date.clock(in: activity.timeZone)
        return date < now && activity.source == .task ? clock : "\(TimeLabel.relative(date, now: now)) · \(clock)"
    }

    @ViewBuilder private func action(_ activity: LiveActivity) -> some View {
        if activity.source == .music {
            IconButton(title: "Play or pause", symbol: stores.player.current?.isPlaying == true ? "pause.fill" : "play.fill") { stores.player.send(.togglePlay) }
        } else if let countdown = activity.countdown {
            CountdownText(countdown: countdown).font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(accent)
            IconButton(title: countdown.isPaused ? "Resume" : "Pause", symbol: countdown.isPaused ? "play.fill" : "pause.fill", action: stores.timers.togglePause)
        } else if let url = activity.joinURL {
            JoinButton(url: url).fixedSize()
        }
    }

    private var missing: [Setup] {
        Setup.allCases.filter {
            switch $0 {
            case .tasks: !showsTasksElsewhere && stores.agenda.tasksAccess != .granted && !stores.appearance.hiddenPages.contains(.tasks)
            case .calendar: stores.agenda.eventsAccess != .granted && !stores.appearance.hiddenPages.contains(.calendar)
            case .learn: stores.learn.topics.isEmpty && !stores.appearance.hiddenPages.contains(.learn)
            case .city: stores.prayer.settings.place == nil && !stores.appearance.hiddenPages.contains(.prayer)
            }
        }
    }

    private func setupRow(_ setup: Setup) -> some View {
        let page: IslandTab = switch setup {
        case .tasks: .tasks
        case .calendar: .calendar
        case .city: .prayer
        case .learn: .learn
        }
        let title = switch setup {
        case .tasks: String(localized: "Connect your tasks")
        case .calendar: String(localized: "Connect your calendar")
        case .city: String(localized: "Choose a city for prayer times")
        case .learn: String(localized: "Pick something to learn")
        }
        return frame(symbol: page.symbol, title: title, detail: nil, isRaised: false, page: page) {
            Image(systemName: "chevron.forward").font(.system(size: 10, weight: .bold)).foregroundStyle(Theme.secondaryText)
        }
    }

    private func frame(symbol: String?, title: String, detail: String?, isRaised: Bool, page: IslandTab, @ViewBuilder action: () -> some View) -> some View {
        HStack(spacing: 8) {
            Button { open(page) } label: {
                HStack(spacing: 8) {
                    if let symbol {
                        self.symbol(symbol)
                    } else {
                        Artwork(store: stores.player, side: 24)
                    }
                    words(title, detail)
                }
                .frame(maxHeight: .infinity)
            }
            .buttonStyle(PressableStyle())
            action()
        }
        .padding(.horizontal, 8).frame(height: Self.rowHeight).pane(radius: 11, isRaised: isRaised)
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: 13, weight: .semibold)).foregroundStyle(accent).frame(width: 24)
    }

    private func words(_ title: String, _ detail: String?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: title).font(.system(size: 12.5, weight: .semibold))
            if let detail, !detail.isEmpty { Text(verbatim: detail).font(.system(size: 10.5, weight: .medium)).monospacedDigit().foregroundStyle(Theme.secondaryText) }
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

private extension Pin.Kind {
    var symbol: String {
        switch self {
        case .task: IslandTab.tasks.symbol
        case .event: IslandTab.calendar.symbol
        case .note: IslandTab.notes.symbol
        case .text: "quote.opening"
        }
    }
}
