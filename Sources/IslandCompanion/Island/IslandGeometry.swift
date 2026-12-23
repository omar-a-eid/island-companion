import CoreGraphics

struct IslandGeometry: Equatable {
    static let defaultSize = CGSize(width: 640, height: 250)
    static let minimumSize = CGSize(width: 560, height: 200)
    static let maximumSize = CGSize(width: 1000, height: 480)
    static let largeSize = CGSize(width: 780, height: 340)
    /// The least a web page needs.
    static let browsingSize = CGSize(width: 780, height: 480)
    /// Room around the open island for its shadow and the spring's overshoot.
    static let margin: CGFloat = 32
    /// How far the island reaches on each side of the notch while it is pointed at or has news.
    static let peekSide: CGFloat = 172
    /// How far a notice drops below the notch when a full-screen app leaves only black beside it.
    static let noticeDrop: CGFloat = 52
    private static let notchlessSize = CGSize(width: 160, height: 28)

    let notchSize: CGSize

    init(notchSize: CGSize?) {
        self.notchSize = notchSize ?? Self.notchlessSize
    }

    static func clamped(_ size: CGSize, in screen: CGRect) -> CGSize {
        let widest = max(min(maximumSize.width, screen.width - margin * 2), minimumSize.width)
        let tallest = max(min(maximumSize.height, screen.height * 0.6), minimumSize.height)
        return CGSize(width: min(max(size.width, minimumSize.width), widest), height: min(max(size.height, minimumSize.height), tallest))
    }

    /// The closed island keeps the notch's height; there is no screen behind the notch, so what it shows sits on either side.
    func closedSize(side: CGFloat = 0, drop: CGFloat = 0) -> CGSize {
        CGSize(width: notchSize.width + side * 2, height: notchSize.height + drop)
    }

    /// The window for the open island at `size`, or the closed one when `size` is nil.
    func frame(for size: CGSize?, side: CGFloat = 0, drop: CGFloat = 0, in screen: CGRect) -> CGRect {
        let size = size.map { CGSize(width: $0.width + Self.margin * 2, height: $0.height + Self.margin) } ?? closedSize(side: side, drop: drop)
        // AppKit rounds window origins, so an odd width would sit half a point off the notch.
        let width = min((size.width / 2).rounded(.up) * 2, screen.width)
        return CGRect(x: screen.midX - width / 2, y: screen.maxY - size.height, width: width, height: size.height)
    }
}
