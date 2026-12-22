import Foundation
import Testing
@testable import IslandCompanion

@Suite struct PrayerTests {
    private func calendar(_ zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    private func minutes(_ city: String, year: Int = 2026, month: Int = 12, day: Int = 22, hour: Int = 12, change: (inout PrayerSettings) -> Void = { _ in }) throws -> [Int] {
        let city = try #require(PrayerCity.with(id: city)), calendar = calendar(city.timeZone)
        var settings = PrayerSettings(place: city.place, method: city.method)
        change(&settings)
        let date = try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: 30)))
        return PrayerCalculator.moments(on: date, settings: settings, calendar: calendar).map {
            calendar.component(.hour, from: $0.date) * 60 + calendar.component(.minute, from: $0.date)
        }
    }

    /// Published times from aladhan.com for 22 December 2026.
    @Test(arguments: [
        ("Dubai", [338, 740, 915, 1058, 1137]), ("Makkah", [332, 739, 923, 1064, 1154]),
        ("Cairo", [314, 714, 881, 1020, 1103]), ("Istanbul", [407, 788, 926, 1066, 1153])
    ])
    func matchesPublishedTimes(city: String, published: [Int]) throws {
        let times = try minutes(city)
        #expect(zip(times, published).allSatisfy { abs($0 - $1) <= 3 }, "\(times) against \(published)")
    }

    @Test func ishaMovesInRamadanOnlyForUmmAlQura() throws {
        let ramadan = try minutes("Makkah", year: 2027, month: 2, day: 15)
        #expect(ramadan[4] - ramadan[3] == 120)
        let usual = try minutes("Makkah")
        #expect(usual[4] - usual[3] == 90)
    }

    @Test func theDayFollowsTheLocalClockAroundMidnight() throws {
        #expect(try minutes("Dubai", hour: 0) == minutes("Dubai", hour: 23))
    }

    @Test func adjustmentsAndHanafiAsrApply() throws {
        let usual = try minutes("Dubai")
        #expect(try minutes("Dubai") { $0.adjustments[.fajr] = -4 }[0] == usual[0] - 4)
        #expect(try minutes("Dubai") { $0.isHanafi = true }[2] > usual[2] + 20)
    }

    @Test func noPlaceOrAnImpossibleOneMeansNoTimes() {
        let calendar = calendar("Asia/Dubai")
        #expect(PrayerCalculator.moments(on: .now, settings: PrayerSettings(), calendar: calendar).isEmpty)
        #expect(PrayerCalculator.moments(on: .now, settings: PrayerSettings(place: PrayerPlace(latitude: 200, longitude: 0)), calendar: calendar).isEmpty)
    }

    @Test func cityListIsUsable() {
        #expect(Set(PrayerCity.all.map(\.id)).count == PrayerCity.all.count)
        #expect(PrayerCity.all.allSatisfy { $0.place.isValid && TimeZone(identifier: $0.timeZone) != nil })
    }

    @MainActor @Test func showsTheCitysOwnClockWhereverTheMacIs() throws {
        let defaults = try #require(UserDefaults(suiteName: "prayer-zone-tests"))
        defer { defaults.removePersistentDomain(forName: "prayer-zone-tests") }
        let store = PrayerStore(defaults: defaults)
        for id in ["Dubai", "Los Angeles", "Sydney"] {
            store.choose(try #require(PrayerCity.with(id: id)))
            #expect(store.today(at: .now).map(\.prayer) == Prayer.allCases)
        }
    }

    @MainActor @Test func afterIshaTheNextPrayerIsTomorrowsFajr() throws {
        let defaults = try #require(UserDefaults(suiteName: "prayer-tests"))
        defer { defaults.removePersistentDomain(forName: "prayer-tests") }
        let store = PrayerStore(defaults: defaults)
        store.settings.place = PrayerPlace(latitude: 0, longitude: Double(TimeZone.current.secondsFromGMT()) / 240)
        let isha = try #require(store.today(at: .now).last)
        let next = try #require(store.next(at: isha.date + 60))
        #expect(next.prayer == .fajr && next.date > isha.date)
        #expect(PrayerStore(defaults: defaults).settings == store.settings)
    }
}
