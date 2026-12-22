import Foundation

struct TaskItem: Identifiable, Equatable, Sendable {
    let id: String
    var title: String
    var due: Date?
    var isAllDay = false
    var isImportant = false
    var isDone = false
    var createdAt = Date.distantPast

    func isOverdue(at now: Date) -> Bool { due.map { $0 <= now } ?? false }

    /// Overdue first, then important, then soonest due (undated last), then oldest.
    static func inOrder(_ a: TaskItem, _ b: TaskItem, now: Date) -> Bool {
        if a.isOverdue(at: now) != b.isOverdue(at: now) { return a.isOverdue(at: now) }
        if a.isImportant != b.isImportant { return a.isImportant }
        let (aDue, bDue) = (a.due ?? .distantFuture, b.due ?? .distantFuture)
        return aDue != bDue ? aDue < bDue : a.createdAt < b.createdAt
    }
}

/// What someone typed, such as "!call Ali tomorrow 3pm" or "اتصل بعلي غدا 3 م".
struct TaskDraft: Equatable {
    var title: String
    var due: Date?
    var isAllDay = false
    var isImportant = false

    init(title: String, due: Date?, isAllDay: Bool, isImportant: Bool) {
        (self.title, self.due, self.isAllDay, self.isImportant) = (title, due, isAllDay, isImportant)
    }

    init(_ input: String, now: Date, calendar: Calendar = .current) {
        let input = input.trimmingCharacters(in: .whitespacesAndNewlines)
        var text = String(input.drop { $0 == "!" })
        isImportant = text.count < input.count

        let time = /(?:^|\s)(?:(?:at|الساعة)\s+)?(\d{1,2})(?::([0-5]\d))?(?:\s*(am|pm|ص|م))?(?=\s|$)/.ignoresCase()
        let tomorrow = /(?:^|\s)(?:tomorrow|غدا|غدًا|غداً|بكرة)(?=\s|$)/.ignoresCase()

        let isTomorrow = text.firstMatch(of: tomorrow) != nil
        var clock: (hour: Int, minute: Int)?
        let digits = Self.westernDigits(text)
        for match in digits.matches(of: time) where clock == nil {
            guard match.2 != nil || match.3 != nil,
                  let hour = Self.hour(Int(match.1) ?? 99, meridiem: match.3.map { $0.lowercased() }) else { continue }
            clock = (hour, match.2.flatMap { Int($0) } ?? 0)
            let start = digits.distance(from: digits.startIndex, to: match.range.lowerBound)
            text = "\(text.prefix(start)) \(text.dropFirst(start + match.0.count))"
        }
        if isTomorrow { text = text.replacing(tomorrow, with: " ", maxReplacements: 1) }

        let day = calendar.date(byAdding: .day, value: isTomorrow ? 1 : 0, to: now) ?? now
        if let clock, let date = calendar.date(bySettingHour: clock.hour, minute: clock.minute, second: 0, of: day) {
            due = date > now ? date : calendar.date(byAdding: .day, value: 1, to: date)
        } else if isTomorrow {
            due = calendar.startOfDay(for: day)
            isAllDay = true
        }
        title = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        if title.isEmpty { title = input }
    }

    private static func hour(_ hour: Int, meridiem: String?) -> Int? {
        guard let meridiem else { return (0...23).contains(hour) ? hour : nil }
        guard (1...12).contains(hour) else { return nil }
        return hour % 12 + (["pm", "م"].contains(meridiem) ? 12 : 0)
    }

    private static func westernDigits(_ text: String) -> String {
        String(text.map { character in
            guard !character.isASCII, let value = character.wholeNumberValue, character.isNumber, (0...9).contains(value) else { return character }
            return Character(String(value))
        })
    }
}
