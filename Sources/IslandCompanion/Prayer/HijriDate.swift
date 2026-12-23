import Foundation

@MainActor
enum HijriDate {
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .islamicUmmAlQura)
        formatter.setLocalizedDateFormatFromTemplate("d MMMM y")
        return formatter
    }()

    static func string(from date: Date) -> String { formatter.string(from: date) }
}
