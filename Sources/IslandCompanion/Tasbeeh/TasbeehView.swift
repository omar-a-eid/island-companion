import SwiftUI

struct TasbeehView: View {
    @Bindable var store: TasbeehStore
    @Environment(\.locale) private var locale
    private var progress: Tasbeeh.Progress { store.tasbeeh.progress }
    @Environment(\.accent) private var accent

    var body: some View {
        GeometryReader { proxy in content(height: proxy.size.height) }
    }

    private func content(height: CGFloat) -> some View {
        HStack(spacing: 32) {
            TasbeehCounter(store: store, diameter: min(height / 1.1, 260)).keyboardShortcut(.space, modifiers: [])
            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: 0)
                status
                phrase.padding(.top, 6)
                Spacer(minLength: 8)
                controls
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
        }
        .padding(.horizontal, 6)
    }

    private var status: some View {
        Group {
            if let step = progress.step {
                progress.completedRounds > 0 ? Text("After prayer, complete") : Text("After prayer, \(step + 1) of \(Tasbeeh.afterPrayerPhrases.count)")
            } else if progress.completedRounds > 0 {
                Text("Rounds finished: \(progress.completedRounds)")
            } else {
                Text("Tasbeeh")
            }
        }
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(accent)
    }

    private var phrase: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: progress.phrase.arabic)
                .font(.system(size: progress.phrase == .tahlil ? 23 : 38, weight: .semibold))
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .environment(\.locale, Locale(identifier: "ar"))
            if locale.language.languageCode != .arabic {
                Text(progress.phrase.meaning).font(.system(size: 13)).foregroundStyle(Theme.secondaryText)
            }
        }
        .id(progress.phrase)
        .transition(.opacity)
        .animation(.easeOut(duration: 0.18), value: progress.phrase)
    }

    private var controls: some View {
        HStack(spacing: 4) {
            IconButton(title: "Previous dhikr", symbol: "chevron.backward") { store.move(by: -1) }
            IconButton(title: "Next dhikr", symbol: "chevron.forward") { store.move(by: 1) }
            if store.tasbeeh.dhikr != .afterPrayer { goalPicker.padding(.leading, 8) }
            Spacer()
            IconButton(title: "Undo last count", symbol: "arrow.uturn.backward", action: store.undo)
            IconButton(title: "Start again", symbol: "arrow.counterclockwise", action: store.reset)
        }
    }

    private var goalPicker: some View {
        HStack(spacing: 2) {
            ForEach(Goal.allCases, id: \.self) { goal in
                let isSelected = store.goal == goal
                Button { store.goal = goal } label: {
                    Group {
                        if goal == .open { Image(systemName: "infinity") } else { Text(goal.rawValue, format: .number) }
                    }
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(isSelected ? .black : Theme.secondaryText)
                    .frame(width: 36, height: 22)
                    .background(isSelected ? AnyShapeStyle(accent.gradient) : AnyShapeStyle(.clear), in: .capsule)
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(goal == .open ? Text("No goal") : Text("Goal \(goal.rawValue)"))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .background(Theme.fill, in: .capsule)
    }
}

private extension Phrase {
    var meaning: LocalizedStringKey {
        switch self {
        case .subhanAllah: "SubhanAllah, glory be to Allah"
        case .alhamdulillah: "Alhamdulillah, praise be to Allah"
        case .allahuAkbar: "Allahu Akbar, Allah is the greatest"
        case .laIlahaIllaAllah: "La ilaha illa Allah, there is no god but Allah"
        case .astaghfirullah: "Astaghfirullah, I seek Allah's forgiveness"
        case .salawat: "O Allah, send blessings upon Muhammad"
        case .tahlil: "None has the right to be worshipped but Allah alone"
        }
    }
}
