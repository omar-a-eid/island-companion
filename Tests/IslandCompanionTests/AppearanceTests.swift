import Foundation
import Testing
@testable import IslandCompanion

@Suite struct AppearanceTests {
    static let choices = AccentChoice.Preset.allCases.map(AccentChoice.preset) + stride(from: 0, through: 1, by: 0.05).map { .custom(hue: $0) }

    @Test(arguments: choices) func blackTextIsReadableOnEveryAccent(choice: AccentChoice) {
        func linear(_ value: Double) -> Double { value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4) }
        let rgb = choice.rgb
        let luminance = 0.2126 * linear(rgb.red) + 0.7152 * linear(rgb.green) + 0.0722 * linear(rgb.blue)
        #expect((luminance + 0.05) / 0.05 >= 4.5)
    }

    @MainActor @Test func theChosenLookSurvivesARelaunch() throws {
        let suite = "test-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = AppearanceStore(defaults: defaults)
        store.accent = .custom(hue: 0.4)
        store.surface = .black
        let reopened = AppearanceStore(defaults: defaults)
        #expect(reopened.accent == .custom(hue: 0.4) && reopened.surface == .black)
    }
}
