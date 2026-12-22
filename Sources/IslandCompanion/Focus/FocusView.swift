import SwiftUI

struct FocusView: View {
    let stores: Stores
    @Binding var draft: String
    @Binding var cardDraft: String
    @State private var task: TaskItem?
    @Environment(\.accent) private var accent

    private var timers: TimerStore { stores.timers }

    var body: some View {
        if let countdown = timers.current {
            HStack(spacing: 10) {
                running(countdown)
                if countdown.kind == .rest { rest }
            }
        } else {
            HStack(spacing: 10) {
                focusCard
                timerCard
            }
        }
    }

    // MARK: Nothing running

    private var focusCard: some View {
        card("Focus", "scope") {
            Menu {
                Button("No task") { task = nil }
                ForEach(stores.agenda.openTasks(at: .now).prefix(12)) { item in Button(item.title) { task = item } }
            } label: {
                HStack(spacing: 6) {
                    Text(verbatim: task?.title ?? String(localized: "Choose a task")).lineLimit(1)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .bold))
                }
                .font(.system(size: 12, weight: .medium)).foregroundStyle(task == nil ? Theme.secondaryText : .white)
                .padding(.horizontal, 14).frame(height: 38).pane(radius: 13)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            choices([15, 25, 50]) { timers.begin(Countdown(.focus, minutes: $0, title: task?.title ?? "", taskID: task?.id, now: .now)) }
        }
    }

    private var timerCard: some View {
        card("Timer", "timer") {
            EntryField(prompt: "Minutes and a name: 12 tea", text: $draft) {
                guard let countdown = Countdown.timer(typed: draft, now: .now) else { return }
                timers.begin(countdown)
                draft = ""
            }
            choices([5, 10, 30]) { timers.begin(Countdown(.timer, minutes: $0, now: .now)) }
        }
    }

    private func choices(_ minutes: [Double], start: @escaping (Double) -> Void) -> some View {
        HStack(spacing: 6) {
            ForEach(minutes, id: \.self) { minutes in
                Button { start(minutes) } label: {
                    Text(verbatim: Duration.seconds(minutes * 60).formatted(.units(allowed: [.minutes], width: .abbreviated)))
                        .font(.system(size: 12, weight: .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity).frame(height: 30).pane(radius: 10, isRaised: true)
                }
                .buttonStyle(PressableStyle())
            }
        }
    }

    private func card(_ title: LocalizedStringKey, _ symbol: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.secondaryText)
            Spacer(minLength: 0)
            content()
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .pane(radius: Theme.innerCorner)
    }

    // MARK: Running

    private func running(_ countdown: Countdown) -> some View {
        VStack(spacing: 8) {
            Label { Text(verbatim: countdown.name).lineLimit(1) } icon: { Image(systemName: countdown.symbol) }
                .font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.secondaryText)
            CountdownText(countdown: countdown).font(.system(size: 44, weight: .semibold, design: .rounded)).minimumScaleFactor(0.6)
            TimelineView(.periodic(from: .now, by: 1)) { timeline in
                Capsule().fill(.white.opacity(0.14)).frame(height: 5)
                    .overlay(alignment: .leading) {
                        GeometryReader { proxy in Capsule().fill(accent).frame(width: proxy.size.width * countdown.progress(at: timeline.date)) }
                    }
            }
            .frame(maxWidth: 260).accessibilityHidden(true)
            HStack(spacing: 6) {
                IconButton(title: countdown.isPaused ? "Resume" : "Pause", symbol: countdown.isPaused ? "play.fill" : "pause.fill", action: timers.togglePause)
                IconButton(title: "Add 5 minutes", symbol: "goforward.5") { timers.extend(by: 5) }
                IconButton(title: "Stop", symbol: "stop.fill", action: timers.stop)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .pane(radius: Theme.innerCorner)
    }

    @ViewBuilder private var rest: some View {
        if let id = timers.current?.taskID, let task = stores.agenda.tasks.first(where: { $0.id == id && !$0.isDone }) {
            VStack(spacing: 10) {
                Text("Did you finish it?").font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.secondaryText)
                Text(verbatim: task.title).font(.system(size: 14, weight: .semibold)).lineLimit(2).multilineTextAlignment(.center)
                Button { stores.agenda.setDone(true, task) } label: {
                    Label("Done", systemImage: "checkmark").font(.system(size: 12, weight: .semibold)).padding(.horizontal, 16).frame(height: 28).accentPill(accent)
                }
                .buttonStyle(PressableStyle())
            }
            .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity).pane(radius: Theme.innerCorner)
        } else if !stores.cards.due(at: .now).isEmpty {
            FlashcardsView(store: stores.cards, draft: $cardDraft)
        }
    }
}

/// Counts down by itself; stands still while paused.
struct CountdownText: View {
    let countdown: Countdown

    var body: some View {
        Group {
            if let left = countdown.pausedLeft {
                Text(verbatim: Duration.seconds(left).formatted(.time(pattern: left >= 3600 ? .hourMinuteSecond : .minuteSecond)))
            } else {
                Text(timerInterval: min(Date.now, countdown.end)...countdown.end, countsDown: true)
            }
        }
        .monospacedDigit()
    }
}
