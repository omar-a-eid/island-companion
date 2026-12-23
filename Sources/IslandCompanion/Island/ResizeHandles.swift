import SwiftUI

enum ResizeChange { case to(CGSize), ended, set(CGSize) }

/// Grips on the edges and corners that resize the island. It stays centred, so width changes by twice the drag.
struct ResizeHandles: View {
    let size: CGSize
    let isPointedAt: Bool
    let resize: (ResizeChange) -> Void
    @State private var hovered: Grip?
    @State private var start: (grip: Grip, size: CGSize, pointer: CGPoint)?

    private enum Grip { case left, right, bottom, bottomLeft, bottomRight }

    private static let corner: CGFloat = 34
    /// The margins around the pages: a grip never covers what is on them.
    private static let side = IslandView.sideInset - 3
    private static let bottom: CGFloat = 14
    private static let barLength: CGFloat = 40
    private static let barWidth: CGFloat = 4
    private static let arcInset: CGFloat = 6

    private var active: Grip? { start?.grip ?? hovered }

    var body: some View {
        ZStack(alignment: .bottom) {
            HStack(spacing: 0) {
                handle(.left, side: -1, isVertical: false, .leading) { bar(.left, isUpright: true).padding(.leading, 6) }.frame(width: Self.side)
                Spacer(minLength: 0)
                handle(.right, side: 1, isVertical: false, .trailing) { bar(.right, isUpright: true).padding(.trailing, 6) }.frame(width: Self.side)
            }
            .padding(.top, 40).padding(.bottom, Self.corner)
            handle(.bottom, side: 0, isVertical: true, .bottom) { bar(.bottom, isUpright: false) }.frame(height: Self.bottom)
            HStack(spacing: 0) {
                handle(.bottomLeft, side: -1, isVertical: true, .bottomLeading) { arc(.bottomLeft) }.frame(width: Self.corner, height: Self.corner)
                Spacer(minLength: 0)
                handle(.bottomRight, side: 1, isVertical: true, .bottomTrailing) { arc(.bottomRight).scaleEffect(x: -1) }.frame(width: Self.corner, height: Self.corner)
            }
            if active != nil { hint.transition(.opacity) }
        }
        .animation(.easeOut(duration: 0.15), value: active)
        .animation(.easeOut(duration: 0.2), value: isPointedAt)
        .environment(\.layoutDirection, .leftToRight)
    }

    private var hint: some View {
        Text("Drag to resize · double-click to reset")
            .font(.system(size: 11, weight: .semibold))
            .padding(.horizontal, 12).frame(height: 24)
            .background(.black.opacity(0.8), in: .capsule)
            .padding(.bottom, Self.bottom + 4)
            .allowsHitTesting(false)
    }

    private func brightness(_ grip: Grip) -> Double { active == grip ? 0.95 : isPointedAt ? 0.45 : 0.22 }

    private func bar(_ grip: Grip, isUpright: Bool) -> some View {
        let length = active == grip ? Self.barLength + 14 : Self.barLength
        return Capsule().fill(.white.opacity(brightness(grip)))
            .frame(width: isUpright ? Self.barWidth : length, height: isUpright ? length : Self.barWidth)
    }

    /// Follows the island's own rounded corner.
    private func arc(_ grip: Grip) -> some View {
        let radius = Theme.outerCorner - Self.arcInset
        return Path { path in
            path.addArc(
                center: CGPoint(x: IslandView.sideInset - Theme.gutter + Theme.outerCorner, y: Self.corner - Theme.outerCorner), radius: radius,
                startAngle: .degrees(112), endAngle: .degrees(158), clockwise: false)
        }
        .stroke(.white.opacity(brightness(grip)), style: StrokeStyle(lineWidth: Self.barWidth, lineCap: .round))
    }

    private func handle(_ grip: Grip, side: CGFloat, isVertical: Bool, _ position: FrameResizePosition, @ViewBuilder mark: () -> some View) -> some View {
        mark()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Margin(corner: side != 0 && isVertical ? side : nil, width: Self.side, height: Self.bottom))
            .pointerStyle(.frameResize(position: position))
            .onHover { isInside in
                if isInside { hovered = grip } else if hovered == grip { hovered = nil }
            }
            .gesture(DragGesture(minimumDistance: 1).onChanged { _ in
                // Screen coordinates: the window itself changes size during the drag.
                let pointer = NSEvent.mouseLocation
                let start = start ?? (grip, size, pointer)
                if self.start == nil { self.start = start }
                resize(.to(CGSize(
                    width: start.size.width + (pointer.x - start.pointer.x) * side * 2,
                    height: start.size.height + (isVertical ? start.pointer.y - pointer.y : 0))))
            }.onEnded { _ in
                start = nil
                resize(.ended)
            })
            .simultaneousGesture(TapGesture(count: 2).onEnded { resize(.set(IslandGeometry.defaultSize)) })
            .accessibilityHidden(true)
    }
}

/// A whole edge, or at a corner only its side and bottom margins.
private struct Margin: Shape {
    let corner: CGFloat?
    let width: CGFloat
    let height: CGFloat

    func path(in rect: CGRect) -> Path {
        guard let corner else { return Path(rect) }
        var path = Path(CGRect(x: corner < 0 ? rect.minX : rect.maxX - width, y: rect.minY, width: width, height: rect.height))
        path.addRect(CGRect(x: rect.minX, y: rect.maxY - height, width: rect.width, height: height))
        return path
    }
}
