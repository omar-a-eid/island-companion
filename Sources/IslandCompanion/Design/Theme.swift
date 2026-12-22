import SwiftUI

enum Theme {
    static let secondaryText = Color.white.opacity(0.62)
    static let outerCorner: CGFloat = 32
    static let gutter: CGFloat = 16
    /// Concentric with the island: the same centre, one gutter further in.
    static let innerCorner = outerCorner - gutter
    static let fill = Color.white.opacity(0.08)
    static let open = Animation.spring(duration: 0.42, bounce: 0.24)
    static let close = Animation.spring(duration: 0.36, bounce: 0)
}

struct PressableStyle: ButtonStyle {
    var pressedScale = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? pressedScale : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct IconButton: View {
    let title: LocalizedStringKey
    let symbol: String
    var isSelected = false
    let action: () -> Void
    @State private var isHovering = false
    @Environment(\.accent) private var accent

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .symbolRenderingMode(.monochrome)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isSelected ? accent : isHovering ? .white : Theme.secondaryText)
                .frame(width: 30, height: 24)
                .background(isSelected || isHovering ? Theme.fill : .clear, in: .capsule)
        }
        .buttonStyle(PressableStyle(pressedScale: 0.92))
        .onHover { isHovering = $0 }
        .help(title)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// The notch outline: flares into the screen edge at the top, rounds off at the bottom.
struct IslandShape: Shape {
    var flare: CGFloat
    var corner: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(flare, corner) }
        set { (flare, corner) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        let left = rect.minX + flare, right = rect.maxX - flare
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: left, y: rect.minY + flare), control: CGPoint(x: left, y: rect.minY))
        path.addArc(tangent1End: CGPoint(x: left, y: rect.maxY), tangent2End: CGPoint(x: rect.midX, y: rect.maxY), radius: corner)
        path.addArc(tangent1End: CGPoint(x: right, y: rect.maxY), tangent2End: CGPoint(x: right, y: rect.minY), radius: corner)
        path.addLine(to: CGPoint(x: right, y: rect.minY + flare))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: right, y: rect.minY))
        path.closeSubpath()
        return path
    }
}
