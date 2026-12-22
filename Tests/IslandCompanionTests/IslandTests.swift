import CoreGraphics
import Testing
@testable import IslandCompanion

@Suite struct GeometryTests {
    let screen = CGRect(x: 1440, y: 100, width: 1440, height: 932)

    @Test func staysCenteredAtTheTopOfAnOffsetScreen() {
        for size in [nil, IslandGeometry.defaultSize] {
            let frame = IslandGeometry(notchSize: CGSize(width: 200, height: 37)).frame(for: size, in: screen)
            #expect(frame.maxY == screen.maxY)
            #expect(frame.midX == screen.midX)
        }
    }

    @Test func restsOverTheNotchOnWholePoints() {
        let frame = IslandGeometry(notchSize: CGSize(width: 185, height: 33.5)).frame(for: nil, in: screen)
        #expect(frame.width == 186 && frame.height == 33.5)
        #expect(frame.minX == frame.minX.rounded())
    }

    @Test func worksWithoutANotchAndOnNarrowScreens() {
        let geometry = IslandGeometry(notchSize: nil)
        #expect(geometry.notchSize.height > 0)
        #expect(geometry.frame(for: IslandGeometry.defaultSize, in: CGRect(x: 0, y: 0, width: 500, height: 400)).width == 500)
    }
}

@MainActor @Suite struct ModelTests {
    @Test func unfinishedTextKeepsTheIslandOpen() async throws {
        let model = IslandModel()
        model.open(.tasks)
        model.expand()
        model.draft = "half a thought"
        model.hoverChanged(false)
        try await Task.sleep(for: .milliseconds(700))
        #expect(model.isExpanded)
        model.draft = ""
        model.hoverChanged(false)
        try await Task.sleep(for: .milliseconds(700))
        #expect(!model.isExpanded)
    }

    @Test func aDraftLeftFromEarlierDoesNotHoldTheIslandOpen() async {
        let model = IslandModel()
        model.delays = .none
        model.hasKeyboard = { false }
        model.open(.tasks)
        model.draft = "half a thought"
        model.expand()
        model.hoverChanged(false)
        await model.pending?.value
        #expect(!model.isExpanded && model.draft == "half a thought")
    }

    @Test func passingOverQuicklyDoesNotOpen() async throws {
        let model = IslandModel()
        model.hoverChanged(true)
        model.hoverChanged(false)
        try await Task.sleep(for: .milliseconds(700))
        #expect(!model.isExpanded)
    }
}
