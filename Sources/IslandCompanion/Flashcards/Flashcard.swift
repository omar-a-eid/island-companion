import CryptoKit
import Foundation
import FSRS

struct Flashcard: Codable, Equatable, Identifiable, Sendable {
    let id: String
    var front: String
    var back: String
    var deck = ""
    var source: String?
    var added = Date.now
    var schedule = Card()

    /// The same question in the same deck is the same card, so importing a file twice changes nothing.
    static func id(front: String, deck: String) -> String {
        SHA256.hash(data: Data("\(deck)\u{0}\(front)".utf8)).prefix(12).map { String(format: "%02x", $0) }.joined()
    }

    /// "capital of Oman = Muscat"
    init?(typed text: String, now: Date = .now) {
        let parts = text.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard parts.count == 2, parts.allSatisfy({ !$0.isEmpty }) else { return nil }
        self.init(front: parts[0], back: parts[1], added: now)
    }

    init(id: String? = nil, front: String, back: String, deck: String = "", source: String? = nil, added: Date = .now) {
        self.id = id ?? Self.id(front: front, deck: deck)
        (self.front, self.back, self.deck, self.source, self.added) = (front, back, deck, source, added)
        schedule = Card(due: added)
    }
}

enum Answer: CaseIterable, Sendable {
    case again, hard, good, easy

    fileprivate var rating: Rating {
        switch self {
        case .again: .again
        case .hard: .hard
        case .good: .good
        case .easy: .easy
        }
    }
}

/// When each card comes back, decided by FSRS-6.
struct ReviewPlan: Sendable {
    private let scheduler = FSRS(parameters: FSRSParameters(w: FSRSDefaults.defaultWv6, enableFuzz: false))

    func next(_ card: Flashcard, _ answer: Answer, at now: Date) throws -> Flashcard {
        var card = card
        card.schedule = try scheduler.next(card: card.schedule, now: now, grade: answer.rating).card
        return card
    }
}
