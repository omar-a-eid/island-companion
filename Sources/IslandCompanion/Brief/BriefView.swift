import SwiftUI

struct BriefView: View {
    let stores: Stores
    let open: (IslandTab) -> Void
    @Environment(\.accent) private var accent

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            HStack(spacing: 10) {
                today(timeline.date).frame(width: 190)
                ScrollView {
                    VStack(spacing: 4) { rows(timeline.date) }
                }
                .scrollIndicators(.never)
                .frame(maxWidth: .infinity)
            }
        }
        .task { await stores.weather.refresh(at: stores.prayer.settings.place) }
    }

    private func today(_ now: Date) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(now, format: .dateTime.weekday(.wide)).font(.system(size: 13, weight: .semibold)).foregroundStyle(accent)
            Text(now, format: .dateTime.day().month(.wide)).font(.system(size: 22, weight: .semibold, design: .rounded)).minimumScaleFactor(0.7)
            if stores.prayer.settings.place != nil { Text(verbatim: Self.hijri.string(from: now)).font(.system(size: 11)).foregroundStyle(Theme.secondaryText) }
            Spacer(minLength: 6)
            if let weather = stores.weather.weather(at: stores.prayer.settings.place, now: now) { WeatherSummary(weather: weather) }
        }
        .lineLimit(1)
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .pane(radius: Theme.innerCorner)
    }

    @ViewBuilder private func rows(_ now: Date) -> some View {
        let events = stores.agenda.eventsForToday(at: now), tasks = stores.agenda.tasksForToday(at: now), cards = stores.cards.due(at: now).count
        let prayer = stores.prayer.next(at: now)
        ForEach(events.prefix(3)) { event in
            row(.calendar, event.title, event.isAllDay ? String(localized: "All day") : event.start.clock(in: .current))
        }
        ForEach(tasks.prefix(4)) { task in
            row(.tasks, task.title, task.due.map { DayTime.label($0, isAllDay: task.isAllDay) } ?? "", isLate: task.isOverdue(at: now))
        }
        if let prayer { row(.prayer, prayer.prayer.name, prayer.clock) }
        if cards > 0 { row(.cards, String(localized: "Cards to review"), cards.formatted()) }
        if events.isEmpty, tasks.isEmpty, cards == 0, prayer == nil { EmptyMessage(text: "Nothing planned").padding(.top, 40) }
    }

    private func row(_ tab: IslandTab, _ title: String, _ detail: String, isLate: Bool = false) -> some View {
        Button { open(tab) } label: {
            HStack(spacing: 8) {
                Image(systemName: tab.symbol).font(.system(size: 11, weight: .semibold)).foregroundStyle(accent).frame(width: 18)
                Text(verbatim: title).font(.system(size: 12, weight: .medium))
                Spacer(minLength: 6)
                Text(verbatim: detail).font(.system(size: 11, weight: .medium)).monospacedDigit().foregroundStyle(isLate ? .orange : Theme.secondaryText)
            }
            .lineLimit(1).padding(.horizontal, 10).frame(height: 30).pane(radius: 10)
        }
        .buttonStyle(PressableStyle())
    }

    private static let hijri: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .islamicUmmAlQura)
        formatter.setLocalizedDateFormatFromTemplate("d MMMM y")
        return formatter
    }()
}

struct WeatherSummary: View {
    let weather: Weather

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Image(systemName: weather.symbol).symbolRenderingMode(.multicolor)
                Text(verbatim: Weather.format(weather.temperature)).fontWeight(.semibold)
                Text(verbatim: weather.summary).font(.system(size: 12)).foregroundStyle(Theme.secondaryText)
            }
            .font(.system(size: 16))
            Text("High \(Weather.format(weather.high)) · Low \(Weather.format(weather.low)) · Rain \(weather.rainChance.formatted(.percent))")
                .font(.system(size: 10, weight: .medium)).foregroundStyle(Theme.secondaryText).minimumScaleFactor(0.8)
            Link("Weather: Open-Meteo", destination: OpenMeteo.site).font(.system(size: 9)).foregroundStyle(Theme.secondaryText)
        }
        .lineLimit(1)
    }
}
