import SwiftUI

struct TasbeehCounter: View {
    let store: TasbeehStore
    let diameter: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accent) private var accent

    private static let openEndedBeads = 33
    private var progress: Tasbeeh.Progress { store.tasbeeh.progress }

    var body: some View {
        Button(action: store.count) {
            ZStack {
                Circle().fill(RadialGradient(
                    colors: [accent.opacity(0.13), .clear], center: .center, startRadius: 0, endRadius: diameter * 0.49))
                BeadRing(count: litBeads, beads: progress.goal ?? Self.openEndedBeads, diameter: diameter)
                VStack(spacing: 0) {
                    Text(progress.count, format: .number)
                        .font(.system(size: diameter * 0.31, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(reduceMotion ? .identity : .numericText(value: Double(progress.count)))
                        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: progress.count)
                    if let goal = progress.goal {
                        Text("of \(goal)").font(.system(size: max(diameter * 0.075, 10), weight: .medium)).foregroundStyle(Theme.secondaryText)
                    }
                }
            }
            .frame(width: diameter * 1.1, height: diameter * 1.1)
            .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .phaseAnimator([false, true, false], trigger: store.completions) { view, isPulsing in
            view.scaleEffect(isPulsing && !reduceMotion ? 1.04 : 1).brightness(isPulsing ? 0.12 : 0)
        } animation: { _ in .spring(duration: 0.28, bounce: 0) }
        .accessibilityLabel("Count \(Text(verbatim: progress.phrase.arabic))")
        .accessibilityValue(Text(progress.count, format: .number))
    }

    private var litBeads: Int {
        guard progress.goal == nil, progress.count > 0 else { return progress.count }
        return (progress.count - 1) % Self.openEndedBeads + 1
    }
}
