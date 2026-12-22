import SwiftUI

/// A thin line that thickens under the pointer and can be dragged from anywhere along it.
struct LineSlider: View {
    let fraction: Double
    let change: (Double) -> Void
    var end: () -> Void = {}
    @State private var isActive = false
    @State private var isHovering = false

    var body: some View {
        GeometryReader { proxy in
            Capsule().fill(.white.opacity(0.18))
                .overlay(alignment: .leading) { Rectangle().fill(.white.opacity(0.92)).frame(width: proxy.size.width * fraction) }
                .clipShape(.capsule)
                .frame(height: isHovering || isActive ? 9 : 5)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged {
                        isActive = true
                        change(min(max($0.location.x / proxy.size.width, 0), 1))
                    }
                    .onEnded { _ in
                        isActive = false
                        end()
                    })
        }
        .frame(height: 16)
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.15), value: isHovering)
        .environment(\.layoutDirection, .leftToRight)
    }
}
