import Foundation
import Observation

/// Something the user keeps in front of them.
struct Pin: Codable, Equatable, Identifiable {
    enum Kind: String, Codable { case task, event, note, text }

    let kind: Kind
    /// The task's, event's or note's own identifier; a text has one made for it.
    let item: String
    var title: String
    /// When an event is over, and its pin with it.
    var end: Date?

    var id: String { "\(kind.rawValue)-\(item)" }

    init(_ task: TaskItem) { (kind, item, title) = (.task, task.id, task.title) }
    init(_ event: EventItem) { (kind, item, title, end) = (.event, event.id, event.title, event.end) }
    init(_ note: NoteItem) { (kind, item, title) = (.note, note.id, note.title) }
    init(text: String) { (kind, item, title) = (.text, UUID().uuidString, text) }
}

@MainActor @Observable
final class PinStore {
    private static let key = "pins"

    /// Newest first.
    private(set) var pins: [Pin] { didSet { defaults.set(try? JSONEncoder().encode(pins), forKey: Self.key) } }
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        pins = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode([Pin].self, from: $0) } ?? []
    }

    func contains(_ pin: Pin) -> Bool { pins.contains { $0.id == pin.id } }

    func toggle(_ pin: Pin, at now: Date = .now) {
        let others = pins.filter { $0.id != pin.id && ($0.end ?? .distantFuture) > now }
        pins = contains(pin) ? others : [pin] + others
    }

    /// Leaves out finished or deleted tasks and past events, and uses each item's current title.
    func visible(tasks: [TaskItem], notes: [NoteItem], at now: Date) -> [Pin] {
        pins.compactMap { pin in
            var pin = pin
            switch pin.kind {
            case .task:
                guard let task = tasks.first(where: { $0.id == pin.item && !$0.isDone }) else { return nil }
                pin.title = task.title
            case .event: if (pin.end ?? .distantFuture) <= now { return nil }
            case .note: pin.title = notes.first { $0.id == pin.item }?.title ?? pin.title
            case .text: break
            }
            return pin
        }
    }
}
