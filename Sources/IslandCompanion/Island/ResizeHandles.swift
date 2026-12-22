import SwiftUI

enum ResizeChange { case to(CGSize), ended, reset }

/// Invisible edges and corners that resize the island. It stays centred, so width changes by twice the drag.
struct ResizeHandles: View {
    let size: CGSize
    let resize: (ResizeChange) -> Void
    @State private var isHovering = false
    @State private var start: (size: CGSize, pointer: CGPoint)?

    private static let edge: CGFloat = 8
    private static let corner: CGFloat = 26

    var body: some View {
        ZStack(alignment: .bottom) {
            HStack(spacing: 0) {
                handle(side: -1, vertical: false, .leading).frame(width: Self.edge)
                Spacer(minLength: 0)
                handle(side: 1, vertical: false, .trailing).frame(width: Self.edge)
            }
            .padding(.top, 40)
            handle(side: 0, vertical: true, .bottom).frame(height: Self.edge + 4)
            HStack(spacing: 0) {
                handle(side: -1, vertical: true, .bottomLeading).frame(width: Self.corner, height: Self.corner)
                Spacer(minLength: 0)
                handle(side: 1, vertical: true, .bottomTrailing).frame(width: Self.corner, height: Self.corner)
            }
            Capsule().fill(.white.opacity(isHovering || start != nil ? 0.7 : 0.22))
                .frame(width: isHovering || start != nil ? 54 : 40, height: 4)
                .padding(.bottom, 6)
                .allowsHitTesting(false)
                .animation(.easeOut(duration: 0.15), value: isHovering)
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func handle(side: CGFloat, vertical: Bool, _ position: FrameResizePosition) -> some View {
        Color.clear
            .contentShape(Rectangle())
            .pointerStyle(.frameResize(position: position))
            .onHover { isHovering = $0 }
            .gesture(DragGesture(minimumDistance: 1).onChanged { _ in
                // Screen coordinates: the window itself changes size during the drag.
                let pointer = NSEvent.mouseLocation
                let start = start ?? (size, pointer)
                if self.start == nil { self.start = start }
                resize(.to(CGSize(
                    width: start.size.width + (pointer.x - start.pointer.x) * side * 2,
                    height: start.size.height + (vertical ? start.pointer.y - pointer.y : 0))))
            }.onEnded { _ in
                start = nil
                resize(.ended)
            })
            .simultaneousGesture(TapGesture(count: 2).onEnded { resize(.reset) })
            .help("Drag to resize, double-click to reset")
            .accessibilityHidden(true)
    }
}
