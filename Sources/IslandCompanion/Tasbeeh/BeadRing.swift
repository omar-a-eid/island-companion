import SwiftUI

struct BeadRing: View {
    let count: Int
    let beads: Int
    let diameter: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accent) private var accent

    private var beadSize: CGFloat { min(.pi * diameter / CGFloat(beads) * 0.62, 9) }

    var body: some View {
        ZStack {
            ForEach(0..<beads, id: \.self) { index in
                let isLit = index < count
                let isLatest = index == count - 1
                Circle()
                    .fill(isLit ? AnyShapeStyle(accent.gradient) : AnyShapeStyle(.white.opacity(0.13)))
                    .frame(width: beadSize, height: beadSize)
                    .scaleEffect(isLatest ? 1.45 : 1)
                    .shadow(color: isLatest ? accent.opacity(0.8) : .clear, radius: 5)
                    .offset(y: -diameter / 2)
                    .rotationEffect(.degrees(Double(index) / Double(beads) * 360))
            }
        }
        .frame(width: diameter + beadSize * 1.45, height: diameter + beadSize * 1.45)
        .animation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0), value: count)
        .accessibilityHidden(true)
    }
}
