import Foundation

/// Finds what was typed among the island's own things, and offers to add it.
struct IslandSearch {
    enum Result: Identifiable, Equatable {
        case page(IslandTab), task(TaskItem), event(EventItem), note(NoteItem), card(Flashcard), add(QuickEntry), play(String), ask(String)

        var id: String {
            switch self {
            case .page(let tab): "page-\(tab.rawValue)"
            case .task(let task): "task-\(task.id)"
            case .event(let event): "event-\(event.id)"
            case .note(let note): "note-\(note.id)"
            case .card(let card): "card-\(card.id)"
            case .add: "add"
            case .play: "play"
            case .ask: "ask"
            }
        }
    }

    private static let limit = 3

    var tasks: [TaskItem] = []
    var events: [EventItem] = []
    var notes: [NoteItem] = []
    var cards: [Flashcard] = []
    var canPlay = false
    var canAsk = false

    /// Pages first, then the user's own things, then what can be done with the text itself.
    func results(for input: String) -> [Result] {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return [] }
        func matches<Item>(_ items: [Item], _ words: (Item) -> [String]) -> [Item] {
            Array(items.filter { words($0).contains { $0.localizedStandardContains(text) } }.prefix(Self.limit))
        }
        var results = matches(IslandTab.allCases) { [$0.title, $0.shortTitle] }.map(Result.page)
        results += matches(tasks.filter { !$0.isDone }) { [$0.title] }.map(Result.task)
        results += matches(events) { [$0.title] }.map(Result.event)
        results += matches(notes) { [$0.title] }.map(Result.note)
        results += matches(cards) { [$0.front, $0.back] }.map(Result.card)
        results.append(.add(QuickEntry(text)))
        if canPlay { results.append(.play(text)) }
        if canAsk { results.append(.ask(text)) }
        return results
    }
}
