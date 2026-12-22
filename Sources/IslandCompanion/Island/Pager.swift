import SwiftUI

/// Decides where a horizontal swipe ends up.
enum Swipe {
    private static let threshold = 0.32
    private static let coast = 0.18
    private static let resistance = 0.55

    /// Pages to move: 1 towards positive travel, -1 towards negative, 0 to spring back.
    static func step(travel: CGFloat, velocity: CGFloat, width: CGFloat) -> Int {
        let landing = travel + velocity * coast
        // A flick back towards the start cancels.
        guard abs(landing) > width * threshold, landing.sign == travel.sign || travel == 0 else { return 0 }
        return landing > 0 ? 1 : -1
    }

    /// Past the last page the content follows less and less.
    static func rubberBand(_ travel: CGFloat, width: CGFloat) -> CGFloat {
        travel * width * resistance / (width + resistance * abs(travel))
    }
}

struct Pager<Page: View>: View {
    let model: IslandModel
    let width: CGFloat
    @ViewBuilder let page: (IslandTab) -> Page

    var body: some View {
        ZStack {
            page(model.tab).frame(width: width).id(model.tab).offset(x: model.travel)
            if let neighbour = model.neighbour {
                page(neighbour.tab).frame(width: width).id(neighbour.tab)
                    .offset(x: model.travel + CGFloat(neighbour.side) * width)
                    .allowsHitTesting(false)
            }
        }
        // Offsets are in screen directions, whatever the language.
        .environment(\.layoutDirection, .leftToRight)
    }
}
