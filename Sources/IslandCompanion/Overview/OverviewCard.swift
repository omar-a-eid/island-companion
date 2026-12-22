import CoreGraphics

/// The cards the Overview can show, in the user's order.
enum OverviewCard: String, Codable, CaseIterable {
    case tasks, calendar, nowPlaying, notes, tasbeeh, prayer, cards, focus, weather, device

    static let standard: [OverviewCard] = [.tasks, .calendar, .nowPlaying, .notes, .tasbeeh]

    var tab: IslandTab {
        switch self {
        case .tasks: .tasks
        case .calendar: .calendar
        case .nowPlaying: .nowPlaying
        case .notes: .notes
        case .tasbeeh: .tasbeeh
        case .prayer: .prayer
        case .cards: .cards
        case .focus: .focus
        case .weather: .brief
        case .device: .device
        }
    }

    /// Lists and the counter need a column of their own; the others share one.
    var isTall: Bool { self == .tasks || self == .tasbeeh }
}

enum OverviewLayout {
    static let gap: CGFloat = 10
    private static let columnWidth: CGFloat = 160

    /// The first cards that fit, in columns. Short cards are stacked where the first of them stands.
    static func columns(_ cards: [OverviewCard], in size: CGSize) -> [[OverviewCard]] {
        let room = max(Int((size.width + gap) / (columnWidth + gap)), 1)
        let rows = size.height > 280 ? 3 : size.height >= 165 ? 2 : 1
        let short = cards.filter { !$0.isTall }
        let tall = Array(cards.filter(\.isTall).prefix(short.isEmpty ? room : max(room - 1, 1)))
        let shown = Array(short.prefix(max(room - tall.count, 0) * rows))
        // Spreads evenly: three cards in two columns become two and one, not three and none.
        let count = min(max(room - tall.count, 0), shown.count)
        let perColumn = count > 0 ? (shown.count + count - 1) / count : 0
        var stacks = perColumn > 0 ? stride(from: 0, to: shown.count, by: perColumn).map { Array(shown[$0..<min($0 + perColumn, shown.count)]) } : []
        var columns: [[OverviewCard]] = []
        for card in cards {
            if tall.contains(card) { columns.append([card]) } else if !card.isTall { columns += stacks; stacks = [] }
        }
        return columns
    }
}
