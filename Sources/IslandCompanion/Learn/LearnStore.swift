import Foundation
import Observation
import os

@MainActor @Observable
final class LearnStore {
    typealias Write = @Sendable (_ prompt: String) async throws -> String

    private struct Saved: Codable {
        var topics: [Topic] = []
        var added: [Tip] = []
        var seen: Set<String> = []
        var liked: Set<String> = []
        var last: String?
        var current: String?
        var reminds = true
        var lastReminder: Date?
    }

    private static let logger = Logger(subsystem: "io.github.island-companion", category: "learn")
    private static let mostAdded = 500
    private static let batch = 6
    private static let longestTitle = 120
    private static let longestText = 1200
    private static let reminderHours = 12..<20

    private(set) var isWriting = false
    private(set) var hasFailed = false
    private(set) var failure: AskFailure?
    private var saved: Saved
    @ObservationIgnored private let included: [Tip]
    @ObservationIgnored private let file: JSONFile<Saved>

    init(folder: URL = AppFolder.url, included: [Tip] = Tip.included()) {
        self.included = included
        file = JSONFile(url: folder.appending(path: "learning.json"))
        do {
            saved = try file.load() ?? Saved()
        } catch {
            Self.logger.error("Learning could not be read: \(error)")
            saved = Saved()
        }
    }

    var topics: [Topic] { saved.topics.filter(\.isOn) }
    var tips: [Tip] { included + saved.added }
    var reminds: Bool { get { saved.reminds } set { change { $0.reminds = newValue } } }

    var current: Tip? {
        let shown = tips.first { $0.id == saved.current }
        if let shown, isOn(shown.topic), !saved.seen.contains(shown.id) { return shown }
        return choose(in: saved, wantsMore: false)
    }

    /// Every topic that comes with the app, then the user's own.
    var choices: [Topic] {
        Topic.Included.allCases.map { included in saved.topics.first { $0.id == included.rawValue } ?? off(included.rawValue) } + saved.topics.filter { $0.included == nil }
    }

    func name(of id: String) -> String { Topic(id: id).name }
    func isLiked(_ tip: Tip) -> Bool { saved.liked.contains(tip.id) }

    // MARK: What the user says

    func setOn(_ isOn: Bool, _ topic: Topic) {
        change { saved in
            if let index = saved.topics.firstIndex(where: { $0.id == topic.id }) {
                if isOn, !saved.topics[index].isOn { saved.topics[index].turn = max(saved.topics[index].turn, Self.earliestTurn(saved)) }
                saved.topics[index].isOn = isOn
            } else if isOn {
                Self.join(topic.id, &saved)
            }
        }
    }

    func add(topicNamed name: String) -> Bool {
        guard let topic = Topic(named: name) else { return false }
        setOn(true, topic)
        return true
    }

    /// Liking says to bring more of the topic; taking it back undoes that.
    func toggleLike(_ tip: Tip) {
        let isLiked = isLiked(tip)
        change { saved in
            if isLiked { saved.liked.remove(tip.id) } else { saved.liked.insert(tip.id) }
            if let index = saved.topics.firstIndex(where: { $0.id == tip.topic }) { saved.topics[index].like(!isLiked) }
        }
    }

    func answer(_ tip: Tip, _ verdict: Verdict) {
        change { saved in
            if let index = saved.topics.firstIndex(where: { $0.id == tip.topic }) { saved.topics[index].learn(from: verdict) }
            saved.seen.insert(tip.id)
            saved.last = tip.topic
            saved.current = choose(in: saved, wantsMore: verdict == .more)?.id
        }
    }

    /// Reads everything again, keeping what was learned about each topic.
    func startOver() { change { $0.seen = [] } }

    // MARK: New tips

    /// Whether AI may write about it.
    static func canBeWritten(_ topic: Topic) -> Bool { topic.included != .islam && !Religion.covers(topic: topic.name) }
    static func canBeWritten(_ tip: Tip) -> Bool { canBeWritten(Topic(id: tip.topic)) && !Religion.isMentioned(in: "\(tip.title) \(tip.text)") }
    func unread(_ topic: Topic) -> Int { tips.count { $0.topic == topic.id && !saved.seen.contains($0.id) } }
    /// Topics with nothing left to read, or nothing yet, that new tips could fill.
    var waiting: [Topic] { topics.filter { Self.canBeWritten($0) && unread($0) == 0 } }
    var empty: [Topic] { topics.filter { topic in !tips.contains { $0.topic == topic.id } } }
    var canWriteMore: Bool { topics.contains(where: Self.canBeWritten) }

    /// Adds tips written elsewhere and turns their topics on. Returns how many were new.
    func add(_ new: [Tip]) -> Int {
        var known = Set(tips.map { Self.key($0) })
        let fresh = new.filter { $0.isWritten != true || Self.canBeWritten($0) && known.insert(Self.key($0)).inserted }.prefix(max(Self.mostAdded - saved.added.count, 0))
        guard !fresh.isEmpty else { return 0 }
        change { saved in
            saved.added += fresh
            for id in Set(fresh.map(\.topic)) where !saved.topics.contains(where: { $0.id == id }) { Self.join(id, &saved) }
        }
        return hasFailed ? 0 : fresh.count
    }

    /// A text the user brings, under the source they name.
    func addOwn(_ text: String, source: String, to topic: Topic) -> Bool {
        guard var tip = Self.tip(topic: topic.id, level: Int(topic.level.rounded()), title: source, text: text, source: nil) else { return false }
        tip.isWritten = nil
        return add([tip]) == 1
    }

    static func tip(topic: String, level: Int, title: String, text: String, source: String?) -> Tip? {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines), text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let topic = Topic(named: topic), !title.isEmpty, !text.isEmpty, title.count <= longestTitle, text.count <= longestText else { return nil }
        return Tip(
            id: UUID().uuidString, topic: topic.id, level: min(max(level, Tip.levels.lowerBound), Tip.levels.upperBound), title: title, text: text, source: source, isWritten: true)
    }

    /// Asks for tips at the user's level about the topics running out first, then the ones they like most. Runs only when they click.
    func writeMore(language: String, using write: Write) async {
        guard !isWriting, canWriteMore else { return }
        (isWriting, failure) = (true, nil)
        defer { isWriting = false }
        do {
            let asked = Set(topics.map(\.id))
            let new = Self.read(try await write(prompt(language: language))).filter { asked.contains($0.topic) }
            failure = add(new) == 0 ? .other : nil
        } catch {
            Self.logger.error("Tips could not be written: \(error)")
            failure = error as? AskFailure ?? .other
        }
    }

    func prompt(language: String) -> String {
        let unread = Dictionary(uniqueKeysWithValues: topics.map { ($0.id, unread($0)) })
        let wanted = topics.filter(Self.canBeWritten).sorted { (unread[$0.id] ?? 0, -$0.interest) < (unread[$1.id] ?? 0, -$1.interest) }.prefix(3)
        let about = wanted.map { "- \($0.name), level \(Int($0.level.rounded())) of 3" }.joined(separator: "\n")
        let names = Set(wanted.map(\.id))
        let known = tips.filter { names.contains($0.topic) }.suffix(60).map(\.title).joined(separator: "; ")
        let liked = tips.filter { saved.liked.contains($0.id) }.suffix(8).map(\.title).joined(separator: "; ")
        return """
            Write \(Self.batch) short things to learn, in \(language), about these topics:
            \(about)
            Each must be true, specific and useful the same day: two or three sentences, no filler. \
            Write nothing about Islam or any religious text, ruling or saying, whatever the topic. \
            Give a "source" only when you are certain of it.
            Already known, do not repeat: \(known)
            Liked before: \(liked)
            Reply with a JSON array only: [{"topic": "one of the topics, exactly as written", "level": 1, "title": "", "text": "", "source": ""}]
            """
    }

    static func read(_ reply: String) -> [Tip] {
        struct Row: Decodable { let topic: String, level: Int, title: String, text: String, source: String? }
        guard let start = reply.firstIndex(of: "["), let end = reply.lastIndex(of: "]"), start < end,
              let rows = try? JSONDecoder().decode([Row].self, from: Data(reply[start...end].utf8)) else { return [] }
        return rows.compactMap { tip(topic: $0.topic, level: $0.level, title: $0.title, text: $0.text, source: $0.source?.isEmpty == false ? $0.source : nil) }
    }

    // MARK: Once a day

    func notice(at now: Date, calendar: Calendar = .current) -> Notice? {
        guard saved.reminds, Self.reminderHours.contains(calendar.component(.hour, from: now)),
              saved.lastReminder.map({ !calendar.isDate($0, inSameDayAs: now) }) ?? true, let tip = current else { return nil }
        change { $0.lastReminder = now }
        return Notice(kind: .learn, level: .normal, title: tip.title, value: "", detail: name(of: tip.topic))
    }

    // MARK: -

    private func isOn(_ topic: String) -> Bool { saved.topics.contains { $0.id == topic && $0.isOn } }

    private func off(_ id: String) -> Topic {
        var topic = Topic(id: id)
        topic.isOn = false
        return topic
    }

    private func choose(in saved: Saved, wantsMore: Bool) -> Tip? {
        TipChoice.next(from: included + saved.added, topics: saved.topics, seen: saved.seen, last: saved.last, wantsMore: wantsMore)
    }

    /// A new topic starts level with the others, so it doesn't take every turn until it has caught up.
    private static func join(_ id: String, _ saved: inout Saved) {
        var topic = Topic(id: id)
        topic.turn = earliestTurn(saved)
        saved.topics.append(topic)
    }

    private static func earliestTurn(_ saved: Saved) -> Double { saved.topics.filter(\.isOn).map(\.turn).min() ?? 0 }

    private static func key(_ tip: Tip) -> String { "\(tip.topic)\u{0}\(tip.title.lowercased())" }

    private func change(_ edit: (inout Saved) -> Void) {
        var edited = saved
        edit(&edited)
        do {
            try file.save(edited)
            (saved, hasFailed) = (edited, false)
        } catch {
            Self.logger.error("Learning could not be saved: \(error)")
            hasFailed = true
        }
    }
}
