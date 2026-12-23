import SwiftUI

struct AppearanceView: View {
    @Bindable var store: AppearanceStore
    let resize: (CGSize) -> Void
    let openSettings: () -> Void
    @Environment(\.accent) private var accent
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 10) {
                heading("Colour")
                HStack(spacing: 2) {
                    ForEach(AccentChoice.Preset.allCases, id: \.self) { swatch($0) }
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Or choose your own").font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.secondaryText)
                    HueSlider(hue: hue)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .pane(radius: Theme.innerCorner)
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    heading("Background")
                    Segments(selection: Binding($store.surface), title: \.title)
                    if reduceTransparency {
                        Text("Reduce Transparency is on in System Settings, so the background stays black.")
                            .font(.system(size: 10)).foregroundStyle(Theme.secondaryText)
                    }
                    heading("Size").padding(.top, 4)
                    Segments(selection: size, title: \.title)
                    heading("Pages").padding(.top, 4)
                    LazyVGrid(columns: Array(repeating: GridItem(spacing: 3), count: 7), spacing: 4) {
                        ForEach(IslandTab.main.filter { $0 != .overview }, id: \.self) { pageToggle($0) }
                    }
                    Button(action: openSettings) {
                        Label("All settings", systemImage: "gearshape")
                    }
                    .buttonStyle(.action(.quiet, fillsWidth: true)).padding(.top, 4)
                }
                .padding(12)
            }
            .scrollIndicators(.never)
            .frame(width: 178)
            .frame(maxHeight: .infinity, alignment: .topLeading)
            .pane(radius: Theme.innerCorner)
        }
    }

    private func pageToggle(_ tab: IslandTab) -> some View {
        let isShown = !store.hiddenPages.contains(tab)
        return Button { store.hiddenPages.formSymmetricDifference([tab]) } label: {
            Image(systemName: tab.symbol)
                .symbolVariant(isShown ? .fill : .none)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isShown ? accent : Theme.secondaryText.opacity(0.6))
                .frame(maxWidth: .infinity).frame(height: 26)
                .background(.white.opacity(isShown ? 0.12 : 0.04), in: .rect(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .help(tab.title)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isShown ? .isSelected : [])
    }

    private var size: Binding<SizeChoice?> {
        Binding { SizeChoice.allCases.first { $0.size == store.islandSize } } set: { if let size = $0?.size { resize(size) } }
    }

    private var hue: Binding<Double?> {
        Binding {
            if case .custom(let hue) = store.accent { hue } else { nil }
        } set: { if let hue = $0 { store.accent = .custom(hue: hue) } }
    }

    private func heading(_ title: LocalizedStringKey) -> some View {
        Text(title).font(.system(size: 13, weight: .semibold))
    }

    private func swatch(_ preset: AccentChoice.Preset) -> some View {
        let choice = AccentChoice.preset(preset)
        let isSelected = store.accent == choice
        return Button { store.accent = choice } label: {
            Circle().fill(choice.color.gradient)
                .overlay { Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.8), .clear], startPoint: .top, endPoint: .bottom), lineWidth: 1) }
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: 28)
                .padding(3)
                .overlay { Circle().strokeBorder(.white.opacity(isSelected ? 0.9 : 0), lineWidth: 2) }
        }
        .buttonStyle(PressableStyle(pressedScale: 0.9))
        .help(preset.title)
        .accessibilityLabel(preset.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct Segments<Choice: CaseIterable & Hashable>: View where Choice.AllCases: RandomAccessCollection {
    @Binding var selection: Choice?
    let title: (Choice) -> LocalizedStringKey

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Choice.allCases, id: \.self) { choice in
                let isSelected = selection == choice
                Button { selection = choice } label: {
                    Text(title(choice))
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .foregroundStyle(isSelected ? .white : Theme.secondaryText)
                        .frame(maxWidth: .infinity).frame(height: 22)
                        .background(.white.opacity(isSelected ? 0.18 : 0), in: .capsule)
                }
                .buttonStyle(PressableStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2).background(.white.opacity(0.06), in: .capsule)
    }
}

private struct HueSlider: View {
    @Binding var hue: Double?
    private static let colors = stride(from: 0.0, through: 1, by: 1.0 / 12).map { AccentChoice.custom(hue: $0).color }
    private static let knob: CGFloat = 22

    var body: some View {
        GeometryReader { proxy in
            let travel = proxy.size.width - Self.knob
            ZStack(alignment: .leading) {
                Capsule().fill(LinearGradient(colors: Self.colors, startPoint: .leading, endPoint: .trailing)).frame(height: 12)
                if let hue {
                    Circle().fill(AccentChoice.custom(hue: hue).color)
                        .strokeBorder(.white, lineWidth: 3)
                        .shadow(color: .black.opacity(0.4), radius: 3, y: 1)
                        .frame(width: Self.knob, height: Self.knob)
                        .offset(x: hue * travel)
                }
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { hue = min(max(($0.location.x - Self.knob / 2) / travel, 0), 1) })
        }
        .frame(height: Self.knob)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityRepresentation {
            Slider(value: Binding { hue ?? 0 } set: { hue = $0 }) { Text("Or choose your own") }
        }
    }
}

private extension AccentChoice.Preset {
    var title: LocalizedStringKey {
        switch self {
        case .sky: "Sky"
        case .mint: "Mint"
        case .lavender: "Lavender"
        case .rose: "Rose"
        case .coral: "Coral"
        case .sand: "Sand"
        case .pearl: "Pearl"
        }
    }
}

private enum SizeChoice: CaseIterable {
    case small, medium, large

    var size: CGSize {
        switch self {
        case .small: IslandGeometry.minimumSize
        case .medium: IslandGeometry.defaultSize
        case .large: IslandGeometry.largeSize
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .small: "Small"
        case .medium: "Medium"
        case .large: "Large"
        }
    }
}

private extension Surface {
    var title: LocalizedStringKey {
        switch self {
        case .glass: "Glass"
        case .black: "Black"
        }
    }
}
