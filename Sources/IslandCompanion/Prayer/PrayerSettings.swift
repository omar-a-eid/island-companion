import Foundation

struct PrayerSettings: Codable, Equatable {
    /// Unset until the user chooses: a guessed city would give wrong prayer times.
    var place: PrayerPlace?
    var method = PrayerMethod.muslimWorldLeague
    var isHanafi = false
    /// Minutes added to the calculated times, to match a local mosque.
    var adjustments: [Prayer: Int] = [:]
}

struct PrayerPlace: Codable, Equatable, Hashable {
    var cityID: String?
    var latitude: Double
    var longitude: Double

    var isValid: Bool { (-90...90).contains(latitude) && (-180...180).contains(longitude) }
}

/// Published conventions; the raw values are the calculation library's own names.
enum PrayerMethod: String, Codable, CaseIterable {
    case dubai, ummAlQura, qatar, kuwait, egyptian, muslimWorldLeague, turkey, karachi, singapore, tehran, northAmerica, moonsightingCommittee
}

struct PrayerCity: Identifiable {
    let id: String
    let arabic: String
    let latitude: Double
    let longitude: Double
    let timeZone: String
    let method: PrayerMethod

    var place: PrayerPlace { PrayerPlace(cityID: id, latitude: latitude, longitude: longitude) }
    func name(isArabic: Bool) -> String { isArabic ? arabic : id }

    static func with(id: String?) -> PrayerCity? { all.first { $0.id == id } }

    /// Cities on this Mac's clock come first.
    static func sorted(for zone: TimeZone, isArabic: Bool) -> (near: [PrayerCity], others: [PrayerCity]) {
        let named = all.sorted { $0.name(isArabic: isArabic).localizedStandardCompare($1.name(isArabic: isArabic)) == .orderedAscending }
        return (named.filter { $0.timeZone == zone.identifier }, named.filter { $0.timeZone != zone.identifier })
    }

    private static func city(_ id: String, _ arabic: String, _ latitude: Double, _ longitude: Double, _ zone: String, _ method: PrayerMethod) -> PrayerCity {
        PrayerCity(id: id, arabic: arabic, latitude: latitude, longitude: longitude, timeZone: zone, method: method)
    }

    static let all: [PrayerCity] = [
        city("Abu Dhabi", "أبوظبي", 24.4539, 54.3773, "Asia/Dubai", .dubai),
        city("Al Ain", "العين", 24.2075, 55.7447, "Asia/Dubai", .dubai),
        city("Dubai", "دبي", 25.2048, 55.2708, "Asia/Dubai", .dubai),
        city("Sharjah", "الشارقة", 25.3463, 55.4209, "Asia/Dubai", .dubai),
        city("Ajman", "عجمان", 25.4052, 55.5136, "Asia/Dubai", .dubai),
        city("Ras Al Khaimah", "رأس الخيمة", 25.8007, 55.9762, "Asia/Dubai", .dubai),
        city("Fujairah", "الفجيرة", 25.1288, 56.3265, "Asia/Dubai", .dubai),
        city("Makkah", "مكة المكرمة", 21.3891, 39.8579, "Asia/Riyadh", .ummAlQura),
        city("Madinah", "المدينة المنورة", 24.5247, 39.5692, "Asia/Riyadh", .ummAlQura),
        city("Riyadh", "الرياض", 24.7136, 46.6753, "Asia/Riyadh", .ummAlQura),
        city("Jeddah", "جدة", 21.4858, 39.1925, "Asia/Riyadh", .ummAlQura),
        city("Dammam", "الدمام", 26.4207, 50.0888, "Asia/Riyadh", .ummAlQura),
        city("Kuwait City", "مدينة الكويت", 29.3759, 47.9774, "Asia/Kuwait", .kuwait),
        city("Doha", "الدوحة", 25.2854, 51.5310, "Asia/Qatar", .qatar),
        city("Manama", "المنامة", 26.2285, 50.5860, "Asia/Bahrain", .ummAlQura),
        city("Muscat", "مسقط", 23.5880, 58.3829, "Asia/Muscat", .muslimWorldLeague),
        city("Salalah", "صلالة", 17.0151, 54.0924, "Asia/Muscat", .muslimWorldLeague),
        city("Sanaa", "صنعاء", 15.3694, 44.1910, "Asia/Aden", .ummAlQura),
        city("Aden", "عدن", 12.7855, 45.0187, "Asia/Aden", .ummAlQura),
        city("Cairo", "القاهرة", 30.0444, 31.2357, "Africa/Cairo", .egyptian),
        city("Alexandria", "الإسكندرية", 31.2001, 29.9187, "Africa/Cairo", .egyptian),
        city("Khartoum", "الخرطوم", 15.5007, 32.5599, "Africa/Khartoum", .egyptian),
        city("Tripoli", "طرابلس", 32.8872, 13.1913, "Africa/Tripoli", .egyptian),
        city("Amman", "عمّان", 31.9539, 35.9106, "Asia/Amman", .muslimWorldLeague),
        city("Jerusalem", "القدس", 31.7683, 35.2137, "Asia/Hebron", .egyptian),
        city("Gaza", "غزة", 31.5017, 34.4668, "Asia/Gaza", .egyptian),
        city("Beirut", "بيروت", 33.8938, 35.5018, "Asia/Beirut", .egyptian),
        city("Damascus", "دمشق", 33.5138, 36.2765, "Asia/Damascus", .egyptian),
        city("Baghdad", "بغداد", 33.3152, 44.3661, "Asia/Baghdad", .egyptian),
        city("Tunis", "تونس", 36.8065, 10.1815, "Africa/Tunis", .muslimWorldLeague),
        city("Algiers", "الجزائر", 36.7538, 3.0588, "Africa/Algiers", .muslimWorldLeague),
        city("Casablanca", "الدار البيضاء", 33.5731, -7.5898, "Africa/Casablanca", .muslimWorldLeague),
        city("Rabat", "الرباط", 34.0209, -6.8416, "Africa/Casablanca", .muslimWorldLeague),
        city("Istanbul", "إسطنبول", 41.0082, 28.9784, "Europe/Istanbul", .turkey),
        city("Ankara", "أنقرة", 39.9334, 32.8597, "Europe/Istanbul", .turkey),
        city("Karachi", "كراتشي", 24.8607, 67.0011, "Asia/Karachi", .karachi),
        city("Lahore", "لاهور", 31.5204, 74.3587, "Asia/Karachi", .karachi),
        city("Islamabad", "إسلام آباد", 33.6844, 73.0479, "Asia/Karachi", .karachi),
        city("Delhi", "دلهي", 28.6139, 77.2090, "Asia/Kolkata", .karachi),
        city("Dhaka", "دكا", 23.8103, 90.4125, "Asia/Dhaka", .karachi),
        city("Kuala Lumpur", "كوالالمبور", 3.1390, 101.6869, "Asia/Kuala_Lumpur", .singapore),
        city("Singapore", "سنغافورة", 1.3521, 103.8198, "Asia/Singapore", .singapore),
        city("Jakarta", "جاكرتا", -6.2088, 106.8456, "Asia/Jakarta", .singapore),
        city("London", "لندن", 51.5074, -0.1278, "Europe/London", .moonsightingCommittee),
        city("Paris", "باريس", 48.8566, 2.3522, "Europe/Paris", .muslimWorldLeague),
        city("Berlin", "برلين", 52.5200, 13.4050, "Europe/Berlin", .muslimWorldLeague),
        city("New York", "نيويورك", 40.7128, -74.0060, "America/New_York", .northAmerica),
        city("Toronto", "تورونتو", 43.6532, -79.3832, "America/Toronto", .northAmerica),
        city("Chicago", "شيكاغو", 41.8781, -87.6298, "America/Chicago", .northAmerica),
        city("Los Angeles", "لوس أنجلوس", 34.0522, -118.2437, "America/Los_Angeles", .northAmerica),
        city("Sydney", "سيدني", -33.8688, 151.2093, "Australia/Sydney", .muslimWorldLeague)
    ]
}
