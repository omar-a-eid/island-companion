import SwiftUI

struct PrayerView: View {
    let store: PrayerStore
    let openSettings: () -> Void
    @Environment(\.accent) private var accent

    var body: some View {
        if store.settings.place == nil {
            VStack(spacing: 10) {
                Image(systemName: "moon.stars").font(.system(size: 26, weight: .medium)).foregroundStyle(accent)
                Text("Choose your city to see prayer times").font(.system(size: 13, weight: .semibold))
                Button(action: openSettings) {
                    Text("Choose a city").font(.system(size: 12, weight: .semibold)).padding(.horizontal, 14).frame(height: 28).accentPill(accent)
                }
                .buttonStyle(PressableStyle())
                Text("Times are calculated on this Mac.").font(.system(size: 11)).foregroundStyle(Theme.secondaryText)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            TimelineView(.everyMinute) { timeline in times(at: timeline.date) }
        }
    }

    private func times(at now: Date) -> some View {
        let next = store.next(at: now)
        return VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                if let next {
                    Text(verbatim: next.prayer.name).font(.system(size: 20, weight: .semibold))
                    Text(verbatim: TimeLabel.relative(next.date, now: now)).font(.system(size: 15, weight: .medium)).foregroundStyle(accent)
                }
                Spacer()
                Button(action: openSettings) {
                    Text(verbatim: placeName).font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.secondaryText)
                }
                .buttonStyle(PressableStyle())
                .help("Change the city or method")
            }
            HStack(spacing: 8) {
                ForEach(store.today(at: now), id: \.prayer) { moment in cell(moment, isNext: moment == next, isPast: moment.date <= now) }
            }
        }
    }

    private var placeName: String {
        PrayerCity.with(id: store.settings.place?.cityID)?.name(isArabic: IslandView.layoutDirection == .rightToLeft) ?? String(localized: "Custom place")
    }

    private func cell(_ moment: PrayerMoment, isNext: Bool, isPast: Bool) -> some View {
        VStack(spacing: 6) {
            Image(systemName: moment.prayer.symbol).symbolVariant(isNext ? .fill : .none).font(.system(size: 17, weight: .medium))
                .foregroundStyle(isNext ? accent : Theme.secondaryText)
            Text(verbatim: moment.prayer.name).font(.system(size: 12, weight: .semibold))
            Text(verbatim: moment.clock)
                .font(.system(size: 13, weight: .medium, design: .rounded)).monospacedDigit()
        }
        .lineLimit(1).minimumScaleFactor(0.8)
        .opacity(isPast ? 0.5 : 1)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .pane(radius: Theme.innerCorner, isRaised: isNext)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isNext ? .isSelected : [])
    }
}
