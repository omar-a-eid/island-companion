import Foundation

@MainActor
struct Greeter {
    private static let key = "welcomed"
    let defaults: UserDefaults

    /// True once, the first time the app runs on this Mac.
    func isFirstTime() -> Bool {
        guard !defaults.bool(forKey: Self.key) else { return false }
        defaults.set(true, forKey: Self.key)
        return true
    }

    static func notice(at now: Date, calendar: Calendar = .current) -> Notice {
        let hour = calendar.component(.hour, from: now)
        let (title, symbol) = switch hour {
        case 4..<12: (String(localized: "Good morning"), "sun.horizon.fill")
        case 12..<17: (String(localized: "Good afternoon"), "sun.max.fill")
        default: (String(localized: "Good evening"), "moon.stars.fill")
        }
        return Notice(kind: .greeting, level: .normal, title: title, value: "", detail: String(localized: "Your island is ready"), customSymbol: symbol)
    }
}
