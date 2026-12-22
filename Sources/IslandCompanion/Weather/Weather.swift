import Foundation

struct Weather: Equatable {
    let temperature: Double
    let feelsLike: Double
    let high: Double
    let low: Double
    let rainChance: Int
    /// World Meteorological Organization code 4677.
    let code: Int
    let isDay: Bool

    static func format(_ celsius: Double) -> String {
        Measurement(value: celsius, unit: UnitTemperature.celsius).formatted(.measurement(width: .narrow, usage: .weather, numberFormatStyle: .number.precision(.fractionLength(0))))
    }

    var symbol: String {
        switch code {
        case 0: isDay ? "sun.max.fill" : "moon.fill"
        case 1, 2: isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 45, 48: "cloud.fog.fill"
        case 51...67, 80...82: "cloud.rain.fill"
        case 71...77, 85, 86: "cloud.snow.fill"
        case 95...99: "cloud.bolt.rain.fill"
        default: "cloud.fill"
        }
    }

    var summary: String {
        switch code {
        case 0: String(localized: "Clear")
        case 1, 2: String(localized: "Partly cloudy")
        case 45, 48: String(localized: "Fog")
        case 51...67, 80...82: String(localized: "Rain")
        case 71...77, 85, 86: String(localized: "Snow")
        case 95...99: String(localized: "Thunderstorm")
        default: String(localized: "Cloudy")
        }
    }
}

/// https://open-meteo.com: no account or key, free for non-commercial use, data under CC BY 4.0.
struct OpenMeteo {
    static let site = URL(string: "https://open-meteo.com/")!
    var load: @Sendable (URL) async throws -> Data = { url in
        let (data, response) = try await URLSession(configuration: .ephemeral).data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    private struct Reply: Decodable {
        struct Current: Decodable { let temperature_2m, apparent_temperature: Double, weather_code, is_day: Int }
        struct Daily: Decodable { let temperature_2m_max, temperature_2m_min: [Double], precipitation_probability_max: [Int?] }
        let current: Current, daily: Daily
    }

    /// One decimal is about 11 km: enough for the weather, too rough to say where someone lives.
    static func url(for place: PrayerPlace) -> URL {
        func rough(_ degrees: Double) -> String { String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), degrees) }
        return URL(string: "https://api.open-meteo.com/v1/forecast")!.appending(queryItems: [
            .init(name: "latitude", value: rough(place.latitude)), .init(name: "longitude", value: rough(place.longitude)),
            .init(name: "current", value: "temperature_2m,apparent_temperature,weather_code,is_day"),
            .init(name: "daily", value: "temperature_2m_max,temperature_2m_min,precipitation_probability_max"),
            .init(name: "timezone", value: "auto"), .init(name: "forecast_days", value: "1"),
        ])
    }

    func weather(at place: PrayerPlace) async throws -> Weather {
        let reply = try JSONDecoder().decode(Reply.self, from: try await load(Self.url(for: place)))
        guard let high = reply.daily.temperature_2m_max.first, let low = reply.daily.temperature_2m_min.first else { throw URLError(.cannotParseResponse) }
        return Weather(
            temperature: reply.current.temperature_2m, feelsLike: reply.current.apparent_temperature, high: high, low: low,
            rainChance: (reply.daily.precipitation_probability_max.first ?? 0) ?? 0, code: reply.current.weather_code, isDay: reply.current.is_day == 1)
    }
}
