import Foundation
import Observation

@MainActor @Observable
final class PrayerStore {
    private static let key = "prayer"

    var settings: PrayerSettings { didSet { defaults.set(try? JSONEncoder().encode(settings), forKey: Self.key) } }
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var cache: (day: Date, zone: TimeZone, settings: PrayerSettings, moments: [PrayerMoment])?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        settings = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(PrayerSettings.self, from: $0) } ?? PrayerSettings()
    }

    func today(at now: Date) -> [PrayerMoment] {
        moments(around: now).filter { calendar.isDate($0.date, inSameDayAs: now) }
    }

    func next(at now: Date) -> PrayerMoment? { moments(around: now).first { $0.date > now } }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = PrayerCity.with(id: settings.place?.cityID).flatMap { TimeZone(identifier: $0.timeZone) } ?? .current
        return calendar
    }

    /// Yesterday to tomorrow, so the night around midnight has both its neighbours.
    func moments(around now: Date) -> [PrayerMoment] {
        let calendar = calendar, day = calendar.startOfDay(for: now)
        if let cache, cache.day == day, cache.zone == calendar.timeZone, cache.settings == settings { return cache.moments }
        let moments = (-1...1)
            .compactMap { calendar.date(byAdding: .day, value: $0, to: day) }
            .flatMap { PrayerCalculator.moments(on: $0, settings: settings, calendar: calendar) }
        cache = (day, calendar.timeZone, settings, moments)
        return moments
    }

    /// A new city brings its usual method; the user can still change it.
    func choose(_ city: PrayerCity) {
        settings.place = city.place
        settings.method = city.method
    }
}
