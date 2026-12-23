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

/// The page, its place's list, and whatever is sliding in beside them.
struct Pager<Page: View, List: View>: View {
    let model: IslandModel
    let layoutDirection: LayoutDirection
    @ViewBuilder let page: (IslandTab) -> Page
    @ViewBuilder let list: (IslandPlace) -> List

    private var staysInPlace: Bool { model.neighbour.map { $0.tab.place == model.tab.place } ?? true }
    private var tabs: [IslandTab] { [model.tab] + (model.neighbour.map { [$0.tab] } ?? []) }
    private var places: [IslandPlace] { (staysInPlace ? [model.tab] : tabs).map(\.place).filter(\.hasList) }

    var body: some View {
        ZStack {
            ForEach(tabs, id: \.self) { tab in
                page(tab)
                    .padding(.leading, tab.place.hasList ? IslandModel.listWidth : 0)
                    .frame(width: model.size.width)
                    .environment(\.layoutDirection, layoutDirection)
                    .offset(x: offset(of: tab))
                    .clipShape(PageArea(listWidth: staysInPlace && tab.place.hasList ? IslandModel.listWidth : 0, isMirrored: layoutDirection == .rightToLeft))
                    .allowsHitTesting(tab == model.tab)
            }
            ForEach(places, id: \.self) { place in
                list(place)
                    .frame(width: model.size.width, alignment: .leading)
                    .environment(\.layoutDirection, layoutDirection)
                    .offset(x: staysInPlace ? 0 : offset(of: place == model.tab.place ? model.tab : model.neighbour?.tab ?? model.tab))
            }
        }
        // Offsets are in screen directions, whatever the language.
        .environment(\.layoutDirection, .leftToRight)
        .clipped()
        // Only a page that has been drawn offscreen can slide in.
        .onChange(of: model.turns) { model.settle() }
    }

    private func offset(of tab: IslandTab) -> CGFloat {
        guard let neighbour = model.neighbour, tab == neighbour.tab else { return model.travel }
        return model.travel + CGFloat(neighbour.side) * model.slideWidth(to: tab)
    }
}

/// Keeps a sliding page from passing under the list beside it.
private struct PageArea: Shape {
    let listWidth: CGFloat
    let isMirrored: Bool

    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: isMirrored ? rect.minX : rect.minX + listWidth, y: rect.minY, width: rect.width - listWidth, height: rect.height))
    }
}
