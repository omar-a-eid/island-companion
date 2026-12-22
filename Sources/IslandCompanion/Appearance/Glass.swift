import SwiftUI

struct IslandSurface: View {
    let shape: IslandShape
    let isGlass: Bool
    let notchSize: CGSize
    /// The cover of what is playing, spread softly behind its page.
    var backdrop: NSImage?
    @Environment(\.accent) private var accent

    var body: some View {
        ZStack {
            if isGlass { glass }
            belowNotch
            if isGlass, let backdrop { cover(backdrop).transition(.opacity) }
        }
        .animation(.easeOut(duration: 0.35), value: backdrop)
    }

    // Closed, only the black band shows and reads as the notch itself. Open, it is dark enough below for white text over any wallpaper.
    private var belowNotch: some View {
        VStack(spacing: 0) {
            Color.black.frame(height: notchSize.height)
            LinearGradient(
                colors: [.black, .black.opacity(isGlass ? 0.62 : 1), .black.opacity(isGlass ? 0.5 : 1)],
                startPoint: .top, endPoint: .bottom)
        }
    }

    private func cover(_ image: NSImage) -> some View {
        Color.clear
            .overlay { Image(nsImage: image).resizable().scaledToFill().blur(radius: 44, opaque: true).saturation(1.3) }
            .overlay(.black.opacity(0.35))
            .opacity(0.6)
            .mask {
                VStack(spacing: 0) {
                    Color.clear.frame(height: notchSize.height)
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .center)
                }
            }
            .allowsHitTesting(false)
    }

    @ViewBuilder private var glass: some View {
        if #available(macOS 26, *) {
            Color.clear.glassEffect(.regular.tint(accent.opacity(0.12)), in: shape)
        } else {
            BehindWindowBlur()
        }
    }
}

private struct BehindWindowBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        (view.material, view.blendingMode, view.state) = (.hudWindow, .behindWindow, .active)
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

extension View {
    @ViewBuilder func glassButton() -> some View {
        if #available(macOS 26, *) {
            glassEffect(.regular.interactive(), in: .circle)
        } else {
            background(.white.opacity(0.14), in: .circle)
        }
    }

    /// A raised pane inside the island: a faint fill with light catching its top edge.
    func pane(radius: CGFloat, isRaised: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(.white.opacity(isRaised ? 0.13 : 0.08), in: shape)
            .overlay {
                shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.24), .white.opacity(0.04)], startPoint: .top, endPoint: .bottom), lineWidth: 0.75)
                    .allowsHitTesting(false)
            }
    }

    func accentPill(_ accent: Color) -> some View {
        foregroundStyle(.black)
            .background(accent.gradient, in: .capsule)
            .overlay {
                Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.7), .clear], startPoint: .top, endPoint: .bottom), lineWidth: 0.75)
                    .allowsHitTesting(false)
            }
    }
}
