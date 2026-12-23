import Foundation
import Testing
@testable import IslandCompanion

@MainActor @Suite struct PinTests {
    private let defaults: UserDefaults
    private let suite = "pins-\(UUID().uuidString)"
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    init() throws { defaults = try #require(UserDefaults(suiteName: suite)) }

    @Test func pinsLastAndTheNewestLeads() {
        defer { defaults.removePersistentDomain(forName: suite) }
        let task = TaskItem(id: "1", title: "Invoice"), store = PinStore(defaults: defaults)
        store.toggle(Pin(task))
        store.toggle(Pin(text: "Gate code 4821"))
        let reopened = PinStore(defaults: defaults)
        #expect(reopened.pins.map(\.title) == ["Gate code 4821", "Invoice"])
        reopened.toggle(Pin(task))
        #expect(!reopened.contains(Pin(task)) && PinStore(defaults: defaults).pins.count == 1)
    }

    @Test func finishedDeletedAndPastThingsLeaveAndNamesStayCurrent() {
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = PinStore(defaults: defaults)
        store.toggle(Pin(TaskItem(id: "1", title: "Old name")), at: now)
        store.toggle(Pin(EventItem(id: "2", title: "Review", start: now, end: now + 60)), at: now)
        func titles(_ tasks: [TaskItem], _ date: Date) -> [String] { store.visible(tasks: tasks, notes: [], at: date).map(\.title) }
        #expect(titles([TaskItem(id: "1", title: "New name")], now) == ["Review", "New name"])
        #expect(titles([TaskItem(id: "1", title: "New name", isDone: true)], now + 60).isEmpty)
        #expect(titles([], now) == ["Review"])
    }

    @Test func aPinWaitsBehindWhatIsHappeningAndCanBeSwitchedOff() {
        var schedule = LiveSchedule(isMusicOn: true, pins: [Pin(text: "a"), Pin(text: "b")])
        #expect(schedule.near(at: now).map(\.source) == [.music, .pin])
        #expect(schedule.near(at: now).last?.pinCount == 2)
        schedule.preferences.hidden = [.pin]
        #expect(schedule.all(at: now).map(\.source) == [.music])
    }

    @Test func typingPinKeepsTheWords() async {
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(QuickEntry("ثبت رمز البوابة ٤٨٢١") == QuickEntry("رمز البوابة ٤٨٢١", as: .pin))
        #expect(QuickEntry("Pint of milk").kind == .task)
        let stores = Stores(defaults: defaults, folder: URL.temporaryDirectory.appending(path: suite))
        #expect(await stores.add(QuickEntry("pin gate code 4821")))
        #expect(stores.pins.pins.map(\.title) == ["gate code 4821"])
    }
}
