import SwiftUI

struct OverviewView: View {
    let stores: Stores
    let open: (IslandTab) -> Void
    @Environment(\.accent) private var accent

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            GeometryReader { proxy in cards(now: timeline.date, in: proxy.size) }
        }
    }

    /// Short or very wide islands put every card in one row; tall ones stack the smaller cards.
    private func cards(now: Date, in size: CGSize) -> some View {
        let isRow = size.height < 165 || size.width > 860
        let isPlaying = stores.player.current != nil
        let row = HStackLayout(spacing: Self.gap)
        let stack = isRow ? AnyLayout(row) : AnyLayout(VStackLayout(spacing: Self.gap))
        // What's playing takes the notes card's place unless there is room for both.
        let showsNotes = !isPlaying || size.height > 280 || size.width > 860
        let stacked = CGFloat((isPlaying ? 1 : 0) + (showsNotes ? 1 : 0) + 1)
        let rowCard = (size.width - Self.tasbeehWidth - Self.gap * (stacked + 1)) / (stacked + 1)
        return row {
            Card(tab: .tasks, detail: taskCount(now), open: open) { tasks(now: now, height: size.height) }
            stack {
                Card(tab: .calendar, open: open) { nextEvent(now: now) }
                if isPlaying { Card(tab: .nowPlaying, open: open) { NowPlayingCard(store: stores.player) } }
                if showsNotes { Card(tab: .notes, open: open) { notes } }
            }
            .frame(width: isRow ? rowCard * stacked + Self.gap * (stacked - 1) : nil)
            Card(tab: .tasbeeh, open: open) { tasbeeh(height: size.height) }.frame(width: Self.tasbeehWidth)
        }
    }

    private static let gap: CGFloat = 10
    private static let tasbeehWidth: CGFloat = 132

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
    @Environment(\.accent) private var accent

    var body: some View {
        Button(access == .denied ? "Open System Settings" : "Connect") {
            if access == .denied {
                URL(string: "x-apple.systempreferences:com.apple.preference.security?\(settingsPane)").map { openURL($0) }
            } else {
                Task { await connect() }
            }
        }
        .buttonStyle(PressableStyle())
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(accent)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct Card<Content: View>: View {
    let tab: IslandTab
    var detail: Int?
    let open: (IslandTab) -> Void
    @ViewBuilder let content: Content
    @State private var isHovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button { open(tab) } label: {
                HStack(spacing: 5) {
                    Image(systemName: tab.symbol)
                    Text(tab.title).lineLimit(1)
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
