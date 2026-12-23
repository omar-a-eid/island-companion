import SwiftUI

/// Every button with words. One `main` action at most in a view; the rest are `quiet`.
struct ActionStyle: ButtonStyle {
    enum Role { case main, quiet, danger }

    var role = Role.main
    var isCompact = false
    var fillsWidth = false

    func makeBody(configuration: Configuration) -> some View {
        ActionBody(configuration: configuration, style: self)
    }
}

extension ButtonStyle where Self == ActionStyle {
    static func action(_ role: ActionStyle.Role = .main, isCompact: Bool = false, fillsWidth: Bool = false) -> ActionStyle {
        ActionStyle(role: role, isCompact: isCompact, fillsWidth: fillsWidth)
    }
}

private struct ActionBody: View {
    let configuration: ButtonStyleConfiguration
    let style: ActionStyle
    @State private var isHovering = false
    @Environment(\.accent) private var accent
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .labelStyle(ActionLabelStyle())
            .font(.system(size: style.isCompact ? 11 : 12.5, weight: .semibold))
            .lineLimit(1)
            .foregroundStyle(text)
            .padding(.horizontal, style.fillsWidth ? 6 : style.isCompact ? 10 : 16)
            .frame(maxWidth: style.fillsWidth ? .infinity : nil)
            .frame(height: style.isCompact ? 22 : 30)
            .background(fill, in: .capsule)
            .overlay { Capsule().strokeBorder(.white.opacity(style.role == .main ? 0 : 0.14), lineWidth: 0.75) }
            .contentShape(.capsule)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(isEnabled ? 1 : 0.45)
            .animation(.easeOut(duration: 0.12), value: isHovering)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
            .onHover { isHovering = $0 }
    }

    private var text: Color {
        switch style.role {
        case .main: .black.opacity(0.85)
        case .quiet: .white
        case .danger: Color(red: 1, green: 0.55, blue: 0.52)
        }
    }

    private var fill: Color {
        let isLit = isHovering || configuration.isPressed
        return switch style.role {
        case .main: isLit ? accent.mix(with: .white, by: 0.25) : accent
        case .quiet: .white.opacity(isLit ? 0.2 : 0.12)
        case .danger: .red.opacity(isLit ? 0.34 : 0.22)
        }
    }
}

private struct ActionLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon.imageScale(.small)
            configuration.title
        }
    }
}

/// A round button with a symbol. `isProminent` keeps its circle visible while nobody points at it.
struct IconButton: View {
    let title: LocalizedStringKey
    let symbol: String
    var isSelected = false
    var isProminent = false
    let action: () -> Void
    @State private var isHovering = false
    @Environment(\.accent) private var accent

    private var side: CGFloat { isProminent ? 32 : 26 }
    private var fill: Color {
        if isSelected { return accent.opacity(isHovering ? 0.3 : 0.2) }
        return .white.opacity(isHovering ? 0.18 : isProminent ? 0.1 : 0)
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .symbolRenderingMode(.monochrome)
                .font(.system(size: isProminent ? 13.5 : 12, weight: .semibold))
                .contentTransition(.symbolEffect(.replace))
                .foregroundStyle(isSelected ? accent : isHovering || isProminent ? .white : .white.opacity(0.75))
                .frame(width: side, height: side)
                .background(fill, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(PressableStyle(pressedScale: 0.9))
        .animation(.easeOut(duration: 0.12), value: isHovering)
        .onHover { isHovering = $0 }
        .help(title)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
