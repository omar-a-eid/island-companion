import Adhan
import Foundation

/// The only file that knows the calculation library. It works offline from coordinates and a date.
enum PrayerCalculator {
    private static let ramadan = 9
    private static let ummAlQuraRamadanDelay = 30

    static func moments(on day: Date, settings: PrayerSettings, calendar: Calendar) -> [PrayerMoment] {
        guard let place = settings.place, place.isValid else { return [] }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let date = gregorian.dateComponents([.year, .month, .day], from: day)

        var parameters = (CalculationMethod(rawValue: settings.method.rawValue) ?? .muslimWorldLeague).params
        parameters.madhab = settings.isHanafi ? .hanafi : .shafi
        func minutes(_ prayer: Prayer) -> Int { settings.adjustments[prayer] ?? 0 }
        parameters.adjustments = PrayerAdjustments(
            fajr: minutes(.fajr), dhuhr: minutes(.dhuhr), asr: minutes(.asr), maghrib: minutes(.maghrib),
            isha: minutes(.isha) + (settings.method == .ummAlQura && isRamadan(day, calendar.timeZone) ? ummAlQuraRamadanDelay : 0))

        guard let times = PrayerTimes(
            coordinates: Coordinates(latitude: place.latitude, longitude: place.longitude), date: date, calculationParameters: parameters)
        else { return [] }
        let dates: [(Prayer, Date)] = [(.fajr, times.fajr), (.dhuhr, times.dhuhr), (.asr, times.asr), (.maghrib, times.maghrib), (.isha, times.isha)]
        return dates.map { PrayerMoment(prayer: $0, date: $1, timeZone: calendar.timeZone) }
    }

    /// The Umm al-Qura calendar moves Isha to two hours after Maghrib in Ramadan.
    private static func isRamadan(_ day: Date, _ zone: TimeZone) -> Bool {
        var hijri = Calendar(identifier: .islamicUmmAlQura)
        hijri.timeZone = zone
        return hijri.component(.month, from: day) == ramadan
    }
}
