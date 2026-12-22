import Foundation
import Observation
import os

/// Off until the user turns it on, because it is the only everyday feature that goes online.
@MainActor @Observable
final class WeatherStore {
    private static let key = "showsWeather"
    private static let freshFor: TimeInterval = 30 * 60
    private static let retryAfter: TimeInterval = 2 * 60
    private static let staleAfter: TimeInterval = 3 * 3600
    private static let logger = Logger(subsystem: "io.github.island-companion", category: "weather")

    var isOn: Bool {
        didSet {
            defaults.set(isOn, forKey: Self.key)
            if !isOn { (loaded, lastTry) = (nil, nil) }
        }
    }
    private var loaded: (weather: Weather, place: PrayerPlace, at: Date)?
    @ObservationIgnored private var lastTry: (place: PrayerPlace, at: Date)?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let source: OpenMeteo

    init(defaults: UserDefaults = .standard, source: OpenMeteo = OpenMeteo()) {
        (self.defaults, self.source) = (defaults, source)
        isOn = defaults.bool(forKey: Self.key)
    }

    func weather(at place: PrayerPlace?, now: Date) -> Weather? {
        guard isOn, let loaded, loaded.place == place, now.timeIntervalSince(loaded.at) < Self.staleAfter else { return nil }
        return loaded.weather
    }

    /// At most one successful request every half hour for a place; a failed one is tried again sooner.
    func refresh(at place: PrayerPlace?, now: Date = .now) async {
        guard isOn, let place, place.isValid else { return }
        if let lastTry, lastTry.place == place, now.timeIntervalSince(lastTry.at) < (loaded?.place == place && loaded?.at == lastTry.at ? Self.freshFor : Self.retryAfter) { return }
        lastTry = (place, now)
        do {
            let weather = try await source.weather(at: place)
            if isOn { loaded = (weather, place, now) }
        } catch {
            Self.logger.error("Weather failed: \(error.localizedDescription)")
        }
    }
}

#if DEBUG
extension WeatherStore {
    func loadSample(_ weather: Weather, at place: PrayerPlace) {
        isOn = true
        (loaded, lastTry) = ((weather, place, .now), (place, .now))
    }
}
#endif
