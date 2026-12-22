import Foundation

enum Prayer: String, Codable, CaseIterable, Sendable {
    case fajr, dhuhr, asr, maghrib, isha

    var name: String {
        switch self {
        case .fajr: String(localized: "Fajr")
        case .dhuhr: String(localized: "Dhuhr")
        case .asr: String(localized: "Asr")
        case .maghrib: String(localized: "Maghrib")
        case .isha: String(localized: "Isha")
        }
    }

    var symbol: String {
        switch self {
        case .fajr: "sunrise"
        case .dhuhr: "sun.max"
        case .asr: "sun.min"
        case .maghrib: "sunset"
        case .isha: "moon.stars"
        }
    }
}

struct PrayerMoment: Equatable, Sendable {
    let prayer: Prayer
    let date: Date
    /// The place's own clock, which may differ from this Mac's.
    var timeZone = TimeZone.current

    var clock: String { date.clock(in: timeZone) }
}

extension Date {
    func clock(in zone: TimeZone) -> String {
        var style = FormatStyle(date: .omitted, time: .shortened)
        style.timeZone = zone
        return formatted(style)
    }
}
