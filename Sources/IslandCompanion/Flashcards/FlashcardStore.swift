import Foundation
import Observation
import os

@MainActor @Observable
final class FlashcardStore {
    enum ImportResult: Equatable { case added(Int), nothingNew, failed }

    private static let logger = Logger(subsystem: "io.github.island-companion", category: "flashcards")

    private(set) var cards: [Flashcard] = []
    private(set) var hasFailed = false
    private(set) var importResult: ImportResult?
    private var lastAnswered: Flashcard?
    @ObservationIgnored private let file: JSONFile<[Flashcard]>
    @ObservationIgnored private let plan = ReviewPlan()

    init(folder: URL = AppFolder.url) {
        file = JSONFile(url: folder.appending(path: "flashcards.json"))
        do {
            cards = try file.load() ?? []
        } catch {
            Self.logger.error("Flashcards could not be read: \(error)")
            hasFailed = true
        }
    }

    func due(at now: Date) -> [Flashcard] { cards.filter { $0.schedule.due <= now }.sorted { $0.schedule.due < $1.schedule.due } }
    func nextDue(after now: Date) -> Date? { cards.map(\.schedule.due).filter { $0 > now }.min() }
    var canUndo: Bool { lastAnswered != nil }

    func add(_ new: [Flashcard]) -> Int {
        var known = Set(cards.map(\.id))
        let fresh = new.filter { known.insert($0.id).inserted }
        guard !fresh.isEmpty, change({ $0 += fresh }) else { return 0 }
        return fresh.count
    }

    func answer(_ card: Flashcard, _ answer: Answer, at now: Date = .now) {
        guard let next = try? plan.next(card, answer, at: now), replace(next) else { return }
        (lastAnswered, importResult) = (card, nil)
    }

    /// How long until the card would return for each answer.
    func wait(_ card: Flashcard, _ answer: Answer, at now: Date) -> TimeInterval? {
        (try? plan.next(card, answer, at: now)).map { $0.schedule.due.timeIntervalSince(now) }
    }

    func undo() {
        guard let card = lastAnswered, replace(card) else { return }
        lastAnswered = nil
    }

    func delete(_ card: Flashcard) {
        _ = change { $0.removeAll { $0.id == card.id } }
        if lastAnswered?.id == card.id { lastAnswered = nil }
    }

    func importCards(from url: URL) {
        do {
            let count = add(try CardImport.cards(from: Data(contentsOf: url)))
            importResult = hasFailed ? .failed : count > 0 ? .added(count) : .nothingNew
        } catch {
            Self.logger.error("Import failed: \(error)")
            importResult = .failed
        }
    }

    private func replace(_ card: Flashcard) -> Bool {
        change { cards in
            if let index = cards.firstIndex(where: { $0.id == card.id }) { cards[index] = card }
        }
    }

    /// Memory follows the disk: a change that can't be saved isn't shown as done.
    private func change(_ edit: (inout [Flashcard]) -> Void) -> Bool {
        var edited = cards
        edit(&edited)
        do {
            try file.save(edited)
            cards = edited
            hasFailed = false
        } catch {
            Self.logger.error("Flashcards could not be saved: \(error)")
            hasFailed = true
        }
        return !hasFailed
    }
}
