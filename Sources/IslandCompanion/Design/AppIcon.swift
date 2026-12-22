#if DEBUG
import SwiftUI

/// The app icon's source: `IslandCompanion -icon <folder>` writes an iconset for `iconutil`.
@MainActor
enum AppIcon {
    static func write(to folder: URL) {
        for size in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let renderer = ImageRenderer(content: AppIconView().frame(width: 1024, height: 1024).scaleEffect(CGFloat(size) / 1024).frame(width: CGFloat(size), height: CGFloat(size)))
                renderer.scale = CGFloat(scale)
                guard let image = renderer.cgImage else { continue }
                let name = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
                try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: folder.appending(path: name))
            }
        }
        NSApp.terminate(nil)
    }
}

/// An island hanging from the notch, holding glass cards, over a morning sky.
private struct AppIconView: View {
    private let plate = RoundedRectangle(cornerRadius: 185, style: .continuous)

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                colors: [Color(red: 0.42, green: 0.78, blue: 1), Color(red: 0.36, green: 0.47, blue: 0.98), Color(red: 0.42, green: 0.27, blue: 0.82)],
                startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(.white.opacity(0.35)).frame(width: 620).blur(radius: 130).offset(x: -190, y: -210)
            IslandShape(flare: 44, corner: 170)
                .fill(LinearGradient(colors: [.black, Color(red: 0.07, green: 0.08, blue: 0.15)], startPoint: .top, endPoint: .bottom))
                .overlay {
                    IslandShape(flare: 44, corner: 170)
                        .stroke(LinearGradient(colors: [.clear, .white.opacity(0.55)], startPoint: .top, endPoint: .bottom), lineWidth: 5)
                }
                .frame(width: 680, height: 590)
                .shadow(color: .black.opacity(0.4), radius: 40, y: 26)
            cards.padding(.top, 130)
        }
        .frame(width: 824, height: 824)
        .clipShape(plate)
        .overlay { plate.strokeBorder(LinearGradient(colors: [.white.opacity(0.6), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: 4) }
        .shadow(color: .black.opacity(0.3), radius: 18, y: 12)
        .frame(width: 1024, height: 1024)
    }

    private var cards: some View {
        HStack(spacing: 28) {
            card(lit: true).frame(width: 236)
            VStack(spacing: 28) {
                card(lit: false)
                card(lit: false).overlay {
                    Circle().fill(LinearGradient(colors: [.white, Color(red: 0.55, green: 0.84, blue: 1)], startPoint: .top, endPoint: .bottom))
                        .padding(34).shadow(color: Color(red: 0.4, green: 0.75, blue: 1), radius: 26)
                }
            }
        }
        .frame(width: 490, height: 370)
    }

    private func card(lit: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 62, style: .continuous)
        return shape
            .fill(lit
                ? LinearGradient(colors: [Color(red: 0.72, green: 0.91, blue: 1), Color(red: 0.36, green: 0.6, blue: 1)], startPoint: .top, endPoint: .bottom)
                : LinearGradient(colors: [.white.opacity(0.3), .white.opacity(0.13)], startPoint: .top, endPoint: .bottom))
            .overlay { shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.75), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: 5) }
    }
}
#endif
