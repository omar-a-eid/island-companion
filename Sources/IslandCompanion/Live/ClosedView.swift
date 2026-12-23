import SwiftUI

/// The closed island: one thing at a time, on both sides of the notch. Pointing at it brings the details and buttons.
struct ClosedView: View {
    let center: LiveCenter
    let player: PlayerStore
    let timers: TimerStore
    let isPeeking: Bool
    let notchWidth: CGFloat
    let open: (IslandTab?) -> Void
    @Environment(\.accent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let activities = isPeeking ? center.all : center.near
        let activity = center.selected(from: activities)
        BesideNotch(notchWidth: notchWidth, inset: isPeeking ? 18 : 14) {
            if let activity { leading(activity) } else { today }
        } trailing: {
            if let activity { trailing(activity) } else { hint }
            if isPeeking, activities.count > 1 { dots(activities, selected: activity) }
        }
        .id(activity?.source)
        .transition(reduceMotion ? AnyTransition.opacity : AnyTransition(.blurReplace))
        .animation(.spring(duration: 0.3, bounce: 0), value: activity?.source)
        .contentShape(Rectangle())
        .onTapGesture { open(activity?.source.tab) }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: Text("Open or close the island")) { open(activity?.source.tab) }
        .accessibilityAdjustableAction { center.move(by: $0 == .increment ? 1 : -1) }
    }

    // MARK: Before the notch

    @ViewBuilder private func leading(_ activity: LiveActivity) -> some View {
        if activity.source == .music {
            Cover(store: player, side: isPeeking ? 25 : 21)
            if isPeeking { TwoLines(title: player.current?.title ?? "", detail: player.current?.artist) } else if center.preferences.rest == .buttons { soundBars }
        } else {
            Image(systemName: activity.symbol).font(.system(size: isPeeking ? 15 : 13, weight: .semibold)).foregroundStyle(accent)
            if isPeeking { TwoLines(title: activity.title, detail: detail(activity)) }
        }
    }

    private func detail(_ activity: LiveActivity) -> String? {
        if activity.pinCount > 1 { return String(localized: "and \(activity.pinCount - 1) more") }
        return activity.session?.status ?? activity.date?.clock(in: activity.timeZone)
    }

    private var today: some View {
        Text(center.now, format: .dateTime.weekday(.wide).day().month(.abbreviated)).font(.system(size: 12, weight: .semibold, design: .rounded))
    }

    // MARK: After the notch

    @ViewBuilder private func trailing(_ activity: LiveActivity) -> some View {
        if activity.source == .music {
            if isPeeking || center.preferences.rest == .icons { soundBars }
            if isPeeking || center.preferences.rest == .buttons { playerButtons }
        } else if let countdown = activity.countdown {
            CountdownText(countdown: countdown).font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.85))
            if isPeeking {
                button(countdown.isPaused ? "Resume" : "Pause", countdown.isPaused ? "play.fill" : "pause.fill", action: timers.togglePause)
                button("Stop", "stop.fill", action: timers.stop)
            }
        } else if let session = activity.session {
            Image(systemName: session.symbol).font(.system(size: 13, weight: .bold)).foregroundStyle(session.state == .waiting ? .orange : .white.opacity(0.85))
                .symbolEffect(.variableColor.iterative, isActive: session.state == .working && isPeeking && !reduceMotion)
                .accessibilityLabel(Text(verbatim: session.status))
        } else if activity.source == .pin {
            Text(activity.pinCount, format: .number).font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.85))
        } else if let date = activity.date {
            Text(verbatim: isPeeking ? TimeLabel.relative(date, now: center.now) : TimeLabel.minutes(date, now: center.now))
                .font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(.white.opacity(0.85))
            if isPeeking, let url = activity.joinURL { JoinButton(url: url).fixedSize() }
        }
    }

    private var soundBars: some View {
        SoundBars(color: NSColor(player.tint ?? accent), isMoving: player.current?.isPlaying == true && !reduceMotion).frame(width: 15, height: 12)
    }

    private var hint: some View {
        Text("Click to open").font(.system(size: 11, weight: .medium)).foregroundStyle(.white.opacity(0.7))
    }

    private var playerButtons: some View {
        HStack(spacing: 2) {
            if isPeeking { button("Previous track", "backward.fill") { player.send(.previous) } }
            button("Play or pause", player.current?.isPlaying == true ? "pause.fill" : "play.fill") { player.send(.togglePlay) }
            button("Next track", "forward.fill") { player.send(.next) }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func button(_ title: LocalizedStringKey, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 13, weight: .semibold))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 25, height: 27)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(pressedScale: 0.86))
        .modifier(SettledClicks(layout: isPeeking))
        .help(title)
        .accessibilityLabel(title)
    }

    private func dots(_ activities: [LiveActivity], selected: LiveActivity?) -> some View {
        VStack(spacing: 3) {
            ForEach(activities) { activity in
                Circle().fill(.white.opacity(activity.source == selected?.source ? 0.95 : 0.35)).frame(width: 3, height: 3)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The island changes under a still pointer when a notice ends or it grows, so a button that has just appeared or moved
/// would take a click meant for the island. Until it settles the click falls through and opens the island.
private struct SettledClicks: ViewModifier {
    private static let settleTime = Duration.milliseconds(400)
    let layout: Bool
    @State private var settledLayout: Bool?

    func body(content: Content) -> some View {
        content
            .allowsHitTesting(settledLayout == layout)
            .task(id: layout) {
                try? await Task.pause(for: Self.settleTime)
                if !Task.isCancelled { settledLayout = layout }
            }
    }
}

/// Two groups at the outer ends of the island, keeping clear of the notch between them.
struct BesideNotch<Leading: View, Trailing: View>: View {
    let notchWidth: CGFloat
    let inset: CGFloat
    @ViewBuilder let leading: Leading
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 8) { leading }.padding(.trailing, 6).frame(maxWidth: .infinity, alignment: .leading)
            Color.clear.frame(width: notchWidth)
            HStack(spacing: 8) { trailing }.padding(.leading, 6).frame(maxWidth: .infinity, alignment: .trailing)
        }
        .lineLimit(1)
        .padding(.horizontal, inset)
        .frame(maxHeight: .infinity)
    }
}

struct TwoLines: View {
    let title: String
    let detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: title).font(.system(size: 11.5, weight: .semibold))
            if let detail, !detail.isEmpty {
                Text(verbatim: detail).font(.system(size: 10, weight: .medium)).foregroundStyle(.white.opacity(0.7)).minimumScaleFactor(0.85)
            }
        }
        .lineLimit(1)
    }
}

@MainActor
enum TimeLabel {
    private static let formatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter
    }()

    private static func wait(_ date: Date, _ now: Date) -> Double { (date.timeIntervalSince(now) / 60).rounded(.up) }

    static func relative(_ date: Date, now: Date) -> String {
        let minutes = wait(date, now)
        if minutes == 0 { return String(localized: "Now") }
        guard minutes > 60 else { return formatter.localizedString(fromTimeInterval: minutes * 60) }
        return Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .narrow))
    }

    /// Short enough for the narrow side of the closed island.
    static func minutes(_ date: Date, now: Date) -> String {
        let minutes = wait(date, now)
        return minutes <= 0 ? String(localized: "Now") : Duration.seconds(minutes * 60).formatted(.units(allowed: [.minutes], width: .narrow))
    }
}
