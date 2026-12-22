import Observation
import SwiftUI

/// Every accent is light enough to carry black text.
enum AccentChoice: Codable, Equatable {
    case preset(Preset)
    case custom(hue: Double)

    enum Preset: String, Codable, CaseIterable {
        case sky, mint, lavender, rose, coral, sand, pearl
    }

    struct RGB: Equatable { let red, green, blue: Double }

    var rgb: RGB {
        switch self {
        case .preset(.sky): RGB(red: 0.47, green: 0.77, blue: 1)
        case .preset(.mint): RGB(red: 0.48, green: 0.92, blue: 0.76)
        case .preset(.lavender): RGB(red: 0.74, green: 0.68, blue: 1)
        case .preset(.rose): RGB(red: 1, green: 0.62, blue: 0.76)
        case .preset(.coral): RGB(red: 1, green: 0.65, blue: 0.52)
        case .preset(.sand): RGB(red: 0.93, green: 0.78, blue: 0.52)
        case .preset(.pearl): RGB(red: 0.94, green: 0.95, blue: 0.97)
        case .custom(let hue): Self.pastel(hue)
        }
    }

    var color: Color { Color(red: rgb.red, green: rgb.green, blue: rgb.blue) }

    private static func pastel(_ hue: Double) -> RGB {
        func channel(_ offset: Double) -> Double {
            let position = (hue + offset).truncatingRemainder(dividingBy: 1) * 6
            return 1 - 0.5 * (1 - min(max(abs(position - 3) - 1, 0), 1))
        }
        return RGB(red: channel(0), green: channel(2.0 / 3), blue: channel(1.0 / 3))
    }
}

enum Surface: String, Codable, CaseIterable { case glass, black }

@MainActor @Observable
final class AppearanceStore {
    private struct Saved: Codable { var accent: AccentChoice; var surface: Surface; var islandSize: CGSize?; var hiddenPages: Set<IslandTab>?; var overviewCards: [OverviewCard]? }
    private static let key = "appearance"

    var accent: AccentChoice { didSet { save() } }
    var surface: Surface { didSet { save() } }
    var islandSize: CGSize { didSet { save() } }
    var hiddenPages: Set<IslandTab> { didSet { save() } }
    var overviewCards: [OverviewCard] { didSet { save() } }
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(Saved.self, from: $0) }
        accent = saved?.accent ?? .preset(.sky)
        surface = saved?.surface ?? .glass
        islandSize = saved?.islandSize ?? IslandGeometry.defaultSize
        hiddenPages = saved?.hiddenPages ?? []
        overviewCards = saved?.overviewCards ?? OverviewCard.standard
    }

    private func save() {
        let saved = Saved(
            accent: accent, surface: surface, islandSize: islandSize, hiddenPages: hiddenPages, overviewCards: overviewCards)
        defaults.set(try? JSONEncoder().encode(saved), forKey: Self.key)
    }
}

extension EnvironmentValues {
    @Entry var accent = AccentChoice.preset(.sky).color
}
