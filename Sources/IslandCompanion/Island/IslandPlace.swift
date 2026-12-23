import Foundation

/// The four names around the notch. Every page belongs to one of them.
enum IslandPlace: CaseIterable {
    case now, plan, prayer, tools

    var pages: [IslandTab] {
        switch self {
        case .now: [.overview, .nowPlaying]
        case .plan: [.brief, .tasks, .calendar, .notes, .focus]
        case .prayer: [.prayer, .tasbeeh]
        case .tools: [.learn, .cards, .shelf, .claude, .device, .appearance]
        }
    }

    /// The Now page needs the whole width, and what plays is one click away on it.
    var hasList: Bool { self != .now }

    var title: String {
        switch self {
        case .now: String(localized: "Now")
        case .plan: String(localized: "Plan")
        case .prayer: String(localized: "Prayer")
        case .tools: String(localized: "Tools")
        }
    }
}

extension IslandTab {
    var place: IslandPlace { IslandPlace.allCases.first { $0.pages.contains(self) } ?? .tools }

    /// The name in its place's list, where there is little room.
    var shortTitle: String {
        switch self {
        case .prayer: String(localized: "Times")
        case .focus: String(localized: "Focus")
        case .cards: String(localized: "Cards")
        case .shelf: String(localized: "Files")
        case .appearance: String(localized: "Look")
        default: title
        }
    }
}
