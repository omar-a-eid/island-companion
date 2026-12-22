import SwiftUI

struct OverviewSettings: View {
    @Bindable var appearance: AppearanceStore

    var body: some View {
        let hidden = OverviewCard.allCases.filter { !appearance.overviewCards.contains($0) }
        VStack(alignment: .leading, spacing: 8) {
            Text("Drag to arrange. The first cards that fit are shown, so a larger island shows more.").font(.callout).foregroundStyle(.secondary)
            List {
                Section("Shown") {
                    ForEach(appearance.overviewCards, id: \.self) { card in row(card, "minus.circle.fill", "Hide") { appearance.overviewCards.removeAll { $0 == card } } }
                        .onMove { appearance.overviewCards.move(fromOffsets: $0, toOffset: $1) }
                }
                if !hidden.isEmpty {
                    Section("Hidden") { ForEach(hidden, id: \.self) { card in row(card, "plus.circle.fill", "Show") { appearance.overviewCards.append(card) } } }
                }
            }
            .clipShape(.rect(cornerRadius: 8))
            Button("Use the standard cards") { appearance.overviewCards = OverviewCard.standard }.disabled(appearance.overviewCards == OverviewCard.standard)
        }
        .padding(20)
    }

    private func row(_ card: OverviewCard, _ symbol: String, _ action: LocalizedStringKey, perform: @escaping () -> Void) -> some View {
        HStack {
            Button(action: perform) { Image(systemName: symbol).foregroundStyle(symbol.hasPrefix("minus") ? .red : .green) }
                .buttonStyle(.plain).help(action).accessibilityLabel(action)
            Label(card == .weather ? "Weather" : card.tab.title, systemImage: card == .weather ? "cloud.sun" : card.tab.symbol)
        }
    }
}
