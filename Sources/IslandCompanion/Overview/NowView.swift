import SwiftUI

struct NowView: View {
    let stores: Stores
    let open: (IslandTab) -> Void
    @Environment(\.accent) private var accent

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            GeometryReader { proxy in cards(now: timeline.date, in: proxy.size) }
        }
        .task { await stores.weather.refresh(at: stores.prayer.settings.place) }
    }

    private func cards(now: Date, in size: CGSize) -> some View {
        let activities = stores.live.comingUp(at: now), listWidth = min(size.width * 0.5, 330)
        let room = CGSize(width: size.width - listWidth - OverviewLayout.gap, height: size.height)
        let columns = OverviewLayout.columns(stores.appearance.overviewCards.filter { isUseful($0, beside: activities, now: now) }, in: room)
        let showsTasks = columns.joined().contains(.tasks)
        return HStack(spacing: OverviewLayout.gap) {
            ComingUp(stores: stores, activities: activities, now: now, height: size.height, showsTasksElsewhere: showsTasks, open: open)
                .frame(width: columns.isEmpty ? nil : listWidth)
            ForEach(columns, id: \.self) { column in
                VStack(spacing: OverviewLayout.gap) { ForEach(column, id: \.self) { card($0, now: now, height: size.height) } }
                    .frame(width: column == [.tasbeeh] && columns.count > 1 ? Self.tasbeehWidth : nil)
            }
        }
    }

    private static let tasbeehWidth: CGFloat = 132

    /// Cards with nothing to say, or whose news is already in the list, leave their place to the next one.
    private func isUseful(_ card: OverviewCard, beside activities: [LiveActivity], now: Date) -> Bool {
        if card != .tasks, activities.contains(where: { $0.source.tab == card.tab }) { return false }
        return switch card {
        case .nowPlaying: stores.player.current != nil
        case .focus: stores.timers.current != nil
        case .weather: stores.weather.weather(at: stores.prayer.settings.place, now: now) != nil
        default: true
        }
    }

    @ViewBuilder private func card(_ card: OverviewCard, now: Date, height: CGFloat) -> some View {
        switch card {
        case .tasks: Card(tab: card.tab, detail: taskCount(now), open: open) { tasks(now: now, height: height) }
        case .calendar: Card(tab: card.tab, open: open) { nextEvent(now: now) }
        case .nowPlaying: Card(tab: card.tab, open: open) { NowPlayingCard(store: stores.player) }
        case .notes: Card(tab: card.tab, open: open) { notes }
        case .tasbeeh: Card(tab: card.tab, open: open) { tasbeeh(height: height) }
        case .prayer:
            let next = stores.prayer.next(at: now)
            Card(tab: card.tab, open: open) { line(next?.prayer.name ?? String(localized: "Choose a city"), next?.clock) }
        case .cards:
            let count = stores.cards.due(at: now).count
            Card(tab: card.tab, detail: count > 0 ? count : nil, open: open) { line(count > 0 ? String(localized: "Cards to review") : String(localized: "All done for now"), nil) }
        case .focus:
            Card(tab: card.tab, open: open) {
                if let countdown = stores.timers.current { CountdownText(countdown: countdown).font(.system(size: 22, weight: .semibold, design: .rounded)) }
            }
        case .weather:
            Card(tab: card.tab, title: String(localized: "Weather"), symbol: "cloud.sun", open: open) {
                if let weather = stores.weather.weather(at: stores.prayer.settings.place, now: now) { WeatherSummary(weather: weather) }
            }
        case .device:
            Card(tab: card.tab, open: open) { DeviceSummary(store: stores.device) }
        }
    }

    private func line(_ title: String, _ detail: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: title).font(.system(size: 13, weight: .semibold))
            if let detail { Text(verbatim: detail).font(.system(size: 11, weight: .medium)).monospacedDigit().foregroundStyle(accent) }
        }
        .lineLimit(1)
    }

    private func taskCount(_ now: Date) -> Int? {
        let count = stores.agenda.openTasks(at: now).count
        return count > 0 ? count : nil
    }

    @ViewBuilder private func tasks(now: Date, height: CGFloat) -> some View {
        let agenda = stores.agenda
        if agenda.tasksAccess != .granted {
            AccessPrompt(message: "Show your Reminders here", access: agenda.tasksAccess, settingsPane: "Privacy_Reminders", connect: agenda.requestTasks)
        } else if agenda.openTasks(at: now).isEmpty {
            EmptyMessage(text: "Nothing to do")
        } else {
            VStack(alignment: .leading, spacing: 5) {
                ForEach(agenda.openTasks(at: now).prefix(max(Int((height - 44) / 34), 1))) { task in
                    HStack(spacing: 6) {
                        TaskCheck(task: task, agenda: agenda)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(task.title).font(.system(size: 12, weight: .medium))
                            if let due = task.due {
                                Text(DayTime.label(due, isAllDay: task.isAllDay)).font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(task.isOverdue(at: now) ? .orange : Theme.secondaryText)
                            }
                        }
                        .lineLimit(1)
                    }
                    .frame(height: 29)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    @ViewBuilder private func nextEvent(now: Date) -> some View {
        let agenda = stores.agenda
        let upcoming = agenda.upcoming(at: now)
        if agenda.eventsAccess != .granted {
            ConnectLink(access: agenda.eventsAccess, settingsPane: "Privacy_Calendars", connect: agenda.requestEvents)
        } else if let event = upcoming.first(where: { !$0.isAllDay }) ?? upcoming.first {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    eventText(event, now: now).frame(minWidth: 110, idealWidth: 110, maxWidth: .infinity, alignment: .leading)
                    if let url = event.joinURL { JoinButton(url: url).fixedSize() }
                }
                VStack(alignment: .leading, spacing: 8) {
                    eventText(event, now: now)
                    if let url = event.joinURL { JoinButton(url: url).fixedSize() }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: .infinity, alignment: .top)
        } else {
            EmptyMessage(text: "Nothing in the next 7 days")
        }
    }

    private func eventText(_ event: EventItem, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(event.title).font(.system(size: 13, weight: .semibold))
            Group {
                if event.isAllDay || event.start.timeIntervalSince(now) > 12 * 3600 {
                    Text(DayTime.label(event.start, isAllDay: event.isAllDay))
                } else if event.start <= now {
                    Text("Now")
                } else {
                    Text(event.start.formatted(.relative(presentation: .numeric, unitsStyle: .abbreviated)))
                }
            }
            .font(.system(size: 11, weight: .medium)).foregroundStyle(accent)
        }
        .lineLimit(1)
    }

    @ViewBuilder private var notes: some View {
        let store = stores.notes
        if store.access != .granted {
            ConnectLink(access: store.access, settingsPane: "Privacy_Automation", connect: store.connect)
        } else if store.notes.isEmpty {
            EmptyMessage(text: "No notes yet")
        } else {
            VStack(alignment: .leading, spacing: 3) {
                ForEach(store.notes.prefix(2)) { note in
                    Button { Task { await store.show(note) } } label: {
                        Text(note.title).font(.system(size: 12, weight: .medium)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(PressableStyle())
                    .help("Open in Notes")
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    // The closing phrase is too long for the card, so it shows its opening words, which stand on their own.
    private var cardPhrase: Phrase {
        let phrase = stores.tasbeeh.tasbeeh.progress.phrase
        return phrase == .tahlil ? .laIlahaIllaAllah : phrase
    }

    private func tasbeeh(height: CGFloat) -> some View {
        VStack(spacing: 8) {
            TasbeehCounter(store: stores.tasbeeh, diameter: min((height - 78) / 1.1, 100))
            Text(verbatim: cardPhrase.arabic)
                .font(.system(size: 14, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct NowPlayingCard: View {
    let store: PlayerStore

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 9) {
                Artwork(store: store, side: 36)
                labels.frame(minWidth: 90, idealWidth: 90, maxWidth: .infinity, alignment: .leading)
                play
            }
            VStack(alignment: .leading, spacing: 6) {
                labels
                HStack { Artwork(store: store, side: 36); play }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var labels: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(store.current?.title ?? "").font(.system(size: 12, weight: .semibold))
            if let artist = store.current?.artist { Text(artist).font(.system(size: 10, weight: .medium)).foregroundStyle(Theme.secondaryText) }
        }
        .lineLimit(1)
    }

    private var play: some View {
        Button { store.send(.togglePlay) } label: {
            Image(systemName: store.current?.isPlaying == true ? "pause.fill" : "play.fill").font(.system(size: 15)).frame(width: 26, height: 30)
        }
        .buttonStyle(PressableStyle(pressedScale: 0.88))
        .accessibilityLabel("Play or pause")
    }
}

/// One-line version of `AccessPrompt` for cards too short to hold it.
private struct ConnectLink: View {
    let access: Access
    let settingsPane: String
    let connect: () async -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button(access == .denied ? "Open System Settings" : "Connect") {
            if access == .denied {
                URL(string: "x-apple.systempreferences:com.apple.preference.security?\(settingsPane)").map { openURL($0) }
            } else {
                Task { await connect() }
            }
        }
        .buttonStyle(.action(.quiet, isCompact: true))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct Card<Content: View>: View {
    let tab: IslandTab
    var title: String?
    var symbol: String?
    var detail: Int?
    let open: (IslandTab) -> Void
    @ViewBuilder let content: Content
    @State private var isHovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button { open(tab) } label: {
                HStack(spacing: 5) {
                    Image(systemName: symbol ?? tab.symbol)
                    Text(title ?? tab.title).lineLimit(1)
                    Spacer(minLength: 0)
                    if let detail { Text(detail, format: .number).monospacedDigit() }
                }
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isHovering ? .white : Theme.secondaryText)
            }
            .buttonStyle(PressableStyle())
            content
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .pane(radius: Theme.innerCorner, isRaised: isHovering)
        .contentShape(.rect(cornerRadius: Theme.innerCorner))
        .onTapGesture { open(tab) }
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.12), value: isHovering)
    }
}
