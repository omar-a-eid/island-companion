import Foundation
import os

struct Tip: Codable, Equatable, Identifiable, Sendable {
    let id: String
    /// The id of its topic.
    let topic: String
    /// 1 for a start, 2 for someone who knows the basics, 3 for depth.
    let level: Int
    let title: String
    let text: String
    var source: String?
    /// Written by an assistant, so the reader is told to check it.
    var isWritten: Bool?

    static let levels = 1...3

    /// The tips that come with the app, in its language.
    static func included(in bundle: Bundle = .main) -> [Tip] {
        do {
            guard let url = bundle.url(forResource: "Tips", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
            return try JSONDecoder().decode([Tip].self, from: Data(contentsOf: url))
        } catch {
            Logger(subsystem: "io.github.island-companion", category: "learn").error("The included tips could not be read: \(error)")
            return []
        }
    }
}

/// Something the user wants to learn about, and what their answers have taught the island about it.
struct Topic: Codable, Equatable, Identifiable {
    enum Included: String, CaseIterable { case programming, marketing, productivity, islam }

    let id: String
    var isOn = true
    var interest = 0.0
    var level = 1.0
    /// Grows with each tip read, slower the more it is liked. The topic with the least is next.
    var turn = 0.0

    var included: Included? { Included(rawValue: id) }

    init(id: String) { self.id = id }

    /// A name typed by the user is its own id.
    init?(named name: String) {
        let name = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        guard !name.isEmpty else { return nil }
        id = Included.allCases.first { $0.rawValue == name.lowercased() || $0.name == name }?.rawValue ?? name
    }

    var name: String { included?.name ?? id }

    mutating func learn(from verdict: Verdict) {
        switch verdict {
        case .easy: level += 0.5
        case .hard: level -= 0.5
        case .right: interest += 0.25
        case .more: interest += 1
        case .skip: interest -= 0.5
        }
        turn += 1 / weight
        level = min(max(level, Double(Tip.levels.lowerBound)), Double(Tip.levels.upperBound))
        interest = min(max(interest, -Self.mostInterest), Self.mostInterest)
    }

    mutating func like(_ isLiked: Bool) { interest = min(max(interest + (isLiked ? 0.5 : -0.5), -Self.mostInterest), Self.mostInterest) }

    /// At most about three times as often as a topic nobody has judged, and never gone.
    private var weight: Double { exp2(interest / 2) }

    private static let mostInterest = 3.0
}

enum Verdict: String, Codable, CaseIterable { case easy, right, hard, more, skip }

extension Topic.Included {
    var name: String {
        switch self {
        case .programming: String(localized: "Programming")
        case .marketing: String(localized: "Marketing")
        case .productivity: String(localized: "Productivity")
        case .islam: String(localized: "Islam")
        }
    }
}

enum TipChoice {
    /// The topic whose turn it is, or the last one again when the user asked for more, then its tip closest to their level.
    static func next(from tips: [Tip], topics: [Topic], seen: Set<String>, last: String?, wantsMore: Bool) -> Tip? {
        let unread = Dictionary(grouping: tips.filter { !seen.contains($0.id) }, by: \.topic)
        let ready = topics.filter { $0.isOn && unread[$0.id] != nil }
        guard let topic = (wantsMore ? ready.first { $0.id == last } : nil) ?? ready.min(by: { $0.turn < $1.turn }) else { return nil }
        return unread[topic.id]?.min { abs(Double($0.level) - topic.level) < abs(Double($1.level) - topic.level) }
    }
}
