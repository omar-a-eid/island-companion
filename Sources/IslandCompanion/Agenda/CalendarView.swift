import SwiftUI

struct CalendarView: View {
    let agenda: AgendaStore

    var body: some View {
        if agenda.eventsAccess == .granted {
            TimelineView(.everyMinute) { timeline in
                let events = agenda.upcoming(at: timeline.date)
                if events.isEmpty {
                    EmptyMessage(text: "Nothing in the next 7 days")
                } else {
                    ScrollView {
                        LazyVStack(spacing: 2) { ForEach(events) { EventRow(event: $0, now: timeline.date) } }
                    }
                    .scrollIndicators(.never)
                }
            }
        } else {
            AccessPrompt(message: "Show your Calendar here", access: agenda.eventsAccess, settingsPane: "Privacy_Calendars", connect: agenda.requestEvents)
        }
    }
}

struct JoinButton: View {
    let url: URL
    @Environment(\.openURL) private var openURL
    @Environment(\.accent) private var accent

    var body: some View {
        Button { openURL(url) } label: {
            Label("Join", systemImage: "video.fill")
                .font(.system(size: 11, weight: .semibold))
                .padding(.horizontal, 10)
                .frame(height: 22)
                .accentPill(accent)
        }
        .buttonStyle(PressableStyle())
        .help(url.host() ?? "")
    }
}

private struct EventRow: View {
    let event: EventItem
    let now: Date
    @Environment(\.accent) private var accent

    var body: some View {
        HStack(spacing: 10) {
            Capsule().fill(event.start <= now ? AnyShapeStyle(accent.gradient) : AnyShapeStyle(.white.opacity(0.2))).frame(width: 3, height: 22)
            Text(event.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
            Spacer(minLength: 8)
            Text(DayTime.label(event.start, isAllDay: event.isAllDay)).font(.system(size: 11, weight: .medium)).monospacedDigit()
                .foregroundStyle(Theme.secondaryText)
            if let url = event.joinURL { JoinButton(url: url) }
        }
        .padding(.horizontal, 8)
        .frame(height: 34)
    }
}
