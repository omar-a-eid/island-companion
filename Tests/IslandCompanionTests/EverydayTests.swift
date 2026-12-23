import Foundation
import Testing
@testable import IslandCompanion

@MainActor @Suite struct EverydayTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func defaults() -> UserDefaults { UserDefaults(suiteName: "everyday-\(UUID().uuidString)")! }

    @Test(arguments: [
        ("Call Ali tomorrow 3pm", QuickEntry.Kind.task, "Call Ali tomorrow 3pm"), ("note buy = sell", .note, "buy = sell"), ("Notes for Ali", .task, "Notes for Ali"),
        ("ملاحظة: اجتماع", .note, "اجتماع"), ("timer 10 tea", .timer, "10 tea"), ("مؤقت ١٠ شاي", .timer, "١٠ شاي"), ("timer for the oven", .task, "timer for the oven"),
        ("capital of Oman = Muscat", .card, "capital of Oman = Muscat"), ("set x=1", .task, "set x=1"), ("note", .task, "note"),
    ])
    func sortsWhatWasTyped(input: String, kind: QuickEntry.Kind, text: String) {
        #expect(QuickEntry(input) == QuickEntry(text, as: kind))
    }

    @Test func weatherSendsOnlyARoughPosition() throws {
        let url = OpenMeteo.url(for: PrayerPlace(latitude: 24.207512, longitude: -55.744796)).absoluteString
        #expect(url.contains("latitude=24.2&longitude=-55.7&") && !url.contains("24.20") && !url.contains("55.74"))
    }

    @Test func weatherStaysOfflineUntilTurnedOnAndAsksOncePerHalfHour() async {
        let calls = Counter()
        let reply = #"{"current":{"temperature_2m":21.4,"apparent_temperature":18.5,"weather_code":0,"is_day":1},"daily":{"temperature_2m_max":[24],"temperature_2m_min":[14],"precipitation_probability_max":[null]}}"#
        let store = WeatherStore(defaults: defaults(), source: OpenMeteo { _ in await calls.add(); return Data(reply.utf8) })
        let place = PrayerPlace(latitude: 24, longitude: 55)
        await store.refresh(at: place, now: now)
        #expect(await calls.count == 0)
        store.isOn = true
        await store.refresh(at: nil, now: now)
        await store.refresh(at: place, now: now)
        await store.refresh(at: place, now: now + 60)
        #expect(await calls.count == 1)
        #expect(store.weather(at: place, now: now)?.high == 24)
        #expect(store.weather(at: place, now: now + 4 * 3600) == nil)
        store.isOn = false
        #expect(store.weather(at: place, now: now) == nil)
        store.isOn = true
        await store.refresh(at: place, now: now + 120)
        #expect(store.weather(at: place, now: now + 120)?.high == 24)
    }

    @Test func aFailedForecastIsAskedForAgainSoon() async {
        let calls = Counter()
        let store = WeatherStore(defaults: defaults(), source: OpenMeteo { _ in await calls.add(); throw URLError(.notConnectedToInternet) })
        let place = PrayerPlace(latitude: 24, longitude: 55)
        store.isOn = true
        await store.refresh(at: place, now: now)
        await store.refresh(at: place, now: now + 60)
        #expect(await calls.count == 1)
        await store.refresh(at: place, now: now + 180)
        #expect(await calls.count == 2)
    }

    @Test func theBriefComesOnceEachMorning() {
        let defaults = defaults(), store = BriefStore(defaults: defaults)
        let day = Calendar.current.startOfDay(for: now)
        func notice(_ hour: Double, _ store: BriefStore) -> Notice? { store.notice(at: day + hour * 3600, tasks: 1, events: 0, cards: 2) }
        #expect(notice(7.9, store) == nil)
        #expect(notice(9, store)?.tab == .brief)
        #expect(notice(9.1, store) == nil && notice(9.2, BriefStore(defaults: defaults)) == nil)
        #expect(notice(24 + 15, store) == nil)
        #expect(notice(48 + 8, store) != nil)
    }

    @Test func overviewShowsTheFirstCardsThatFit() {
        let standard = OverviewCard.standard
        #expect(OverviewLayout.columns(standard, in: CGSize(width: 594, height: 193)) == [[.tasks], [.calendar, .nowPlaying], [.tasbeeh]])
        #expect(OverviewLayout.columns(standard, in: CGSize(width: 594, height: 300)) == [[.tasks], [.calendar, .nowPlaying, .notes], [.tasbeeh]])
        #expect(OverviewLayout.columns(standard, in: CGSize(width: 954, height: 143)) == [[.tasks], [.calendar], [.nowPlaying], [.notes], [.tasbeeh]])
        #expect(OverviewLayout.columns([.device, .prayer, .cards], in: CGSize(width: 594, height: 193)) == [[.device], [.prayer], [.cards]])
        #expect(OverviewLayout.columns([.tasbeeh, .tasks], in: CGSize(width: 594, height: 193)) == [[.tasbeeh], [.tasks]])
        #expect(OverviewLayout.columns([], in: CGSize(width: 594, height: 193)).isEmpty)
    }

    @Test func quickAddStaysOpenUntilDismissed() {
        let model = IslandModel()
        model.delays = .none
        model.cover(with: .add)
        #expect(model.isExpanded && model.cover == .add)
        model.collapse()
        #expect(!model.isExpanded && model.cover == nil)
    }
}

private actor Counter {
    private(set) var count = 0
    func add() { count += 1 }
}

@Suite struct AccessoryTests {
    @Test func readsConnectedDevicesAndTheirWeakestBattery() throws {
        let report = #"{"SPBluetoothDataType":[{"controller_properties":{"x":"y"},"device_connected":[{"Magic Mouse":{"device_address":"A","device_minorType":"Mouse","device_batteryLevelMain":"85%"}},{"AirPods":{"device_address":"B","device_minorType":"Headphones","device_batteryLevelLeft":"9 %","device_batteryLevelRight":"70%","device_batteryLevelCase":"1%"}},{"Speaker":{}}]}]}"#
        let list = try Accessory.list(from: Data(report.utf8))
        #expect(list.map(\.name) == ["AirPods", "Magic Mouse", "Speaker"] && list.map(\.charge) == [0.09, 0.85, nil])
        #expect(list[0].level == .critical && list[1].symbol == "computermouse")
        #expect(try Accessory.list(from: Data(#"{"SPBluetoothDataType":[{}]}"#.utf8)).isEmpty)
    }
}
