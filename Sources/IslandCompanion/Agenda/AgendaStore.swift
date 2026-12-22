import EventKit
import Observation
import os

enum Access { case unknown, granted, denied }

@MainActor @Observable
final class AgendaStore {
    private static let logger = Logger(subsystem: "io.github.island-companion", category: "agenda")
    private static let recentlyDone: TimeInterval = 3600
    private static let daysAhead = 7

    private(set) var tasks: [TaskItem] = []
    private(set) var events: [EventItem] = []
    private(set) var tasksAccess = Access.unknown
    private(set) var eventsAccess = Access.unknown
    private(set) var hasFailed = false
    @ObservationIgnored private let store = EKEventStore()
    @ObservationIgnored private var changes: Task<Void, Never>?

    func start() {
        changes = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: .EKEventStoreChanged).map({ _ in }) {
                await self?.refresh()
            }
        }
        Task { await refresh() }
    }

    func openTasks(at now: Date) -> [TaskItem] {
        tasks.filter { !$0.isDone }.sorted { TaskItem.inOrder($0, $1, now: now) }
    }

    func upcoming(at now: Date) -> [EventItem] { events.filter { $0.end > now } }

    func refresh() async {
        tasksAccess = Self.access(.reminder)
        eventsAccess = Self.access(.event)
        if eventsAccess == .granted { loadEvents() }
        if tasksAccess == .granted { await loadTasks() }
    }

    func requestTasks() async { await request { try await self.store.requestFullAccessToReminders() } }
    func requestEvents() async { await request { try await self.store.requestFullAccessToEvents() } }

    func add(_ draft: TaskDraft) -> Bool {
        attempt {
            guard let list = store.defaultCalendarForNewReminders() ?? store.calendars(for: .reminder).first(where: \.allowsContentModifications) else { throw CocoaError(.fileNoSuchFile) }
            let reminder = EKReminder(eventStore: store)
            reminder.title = draft.title
            reminder.calendar = list
            reminder.priority = Self.priority(draft.isImportant)
            if let due = draft.due {
                let units: Set<Calendar.Component> = draft.isAllDay
                    ? [.calendar, .year, .month, .day] : [.calendar, .timeZone, .year, .month, .day, .hour, .minute]
                reminder.dueDateComponents = Calendar(identifier: .gregorian).dateComponents(units, from: due)
                if !draft.isAllDay { reminder.addAlarm(EKAlarm(absoluteDate: due)) }
            }
            try store.save(reminder, commit: true)
            tasks.append(Self.item(reminder))
        }
    }

    func setDone(_ isDone: Bool, _ task: TaskItem) { change(task) { $0.isCompleted = isDone } }
    func setImportant(_ isImportant: Bool, _ task: TaskItem) { change(task) { $0.priority = Self.priority(isImportant) } }

    func delete(_ task: TaskItem) {
        _ = attempt {
            try store.remove(try reminder(task), commit: true)
            tasks.removeAll { $0.id == task.id }
        }
    }

    private func change(_ task: TaskItem, _ edit: (EKReminder) -> Void) {
        _ = attempt {
            let reminder = try reminder(task)
            edit(reminder)
            try store.save(reminder, commit: true)
            if let index = tasks.firstIndex(where: { $0.id == task.id }) { tasks[index] = Self.item(reminder) }
        }
    }

    private func reminder(_ task: TaskItem) throws -> EKReminder {
        guard let reminder = store.calendarItem(withIdentifier: task.id) as? EKReminder else { throw CocoaError(.fileNoSuchFile) }
        return reminder
    }

    private func attempt(_ work: () throws -> Void) -> Bool {
        do {
            try work()
            hasFailed = false
        } catch {
            Self.logger.error("Reminders change failed: \(error)")
            hasFailed = true
        }
        return !hasFailed
    }

    private func request(_ ask: () async throws -> Bool) async {
        do { _ = try await ask() } catch { Self.logger.error("Access request failed: \(error)") }
        await refresh()
    }

    private func loadTasks() async {
        let open = await fetch(store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil))
        let done = await fetch(store.predicateForCompletedReminders(
            withCompletionDateStarting: .now - Self.recentlyDone, ending: nil, calendars: nil))
        tasks = open + done
    }

    private func loadEvents() {
        let end = Calendar.current.date(byAdding: .day, value: Self.daysAhead, to: .now) ?? .now
        events = store.events(matching: store.predicateForEvents(withStart: .now, end: end, calendars: nil))
            .filter { event in event.status != .canceled && event.attendees?.contains { $0.isCurrentUser && $0.participantStatus == .declined } != true }
            .map { event in
                EventItem(
                    id: "\(event.calendarItemIdentifier)-\(event.startDate.timeIntervalSince1970)", title: event.title ?? "",
                    start: event.startDate, end: event.endDate, isAllDay: event.isAllDay,
                    joinURL: EventItem.joinURL(in: [event.url?.absoluteString, event.location, event.notes]))
            }
            .sorted { $0.start < $1.start }
    }

    private func fetch(_ predicate: NSPredicate) async -> [TaskItem] {
        await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { @Sendable reminders in
                continuation.resume(returning: (reminders ?? []).map(Self.item))
            }
        }
    }

    private static func access(_ type: EKEntityType) -> Access {
        switch EKEventStore.authorizationStatus(for: type) {
        case .fullAccess: .granted
        case .notDetermined: .unknown
        default: .denied
        }
    }

    nonisolated private static func priority(_ isImportant: Bool) -> Int {
        Int((isImportant ? EKReminderPriority.high : .none).rawValue)
    }

    nonisolated private static func item(_ reminder: EKReminder) -> TaskItem {
        let components = reminder.dueDateComponents
        let isAllDay = components != nil && components?.hour == nil
        let calendar = Calendar(identifier: .gregorian)
        var due = components.flatMap { calendar.date(from: $0) }
        // An all-day reminder only becomes overdue when its day has ended.
        if isAllDay, let day = due { due = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: day))?.addingTimeInterval(-1) }
        return TaskItem(
            id: reminder.calendarItemIdentifier, title: reminder.title ?? "", due: due, isAllDay: isAllDay,
            isImportant: (1...4).contains(reminder.priority), isDone: reminder.isCompleted,
            createdAt: reminder.creationDate ?? .distantPast)
    }
}

#if DEBUG
extension AgendaStore {
    func loadSample(tasks: [TaskItem], events: [EventItem]) {
        (self.tasks, self.events, tasksAccess, eventsAccess) = (tasks, events, .granted, .granted)
    }
}
#endif
