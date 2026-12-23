import SwiftUI

struct WelcomeView: View {
    let start: () -> Void
    @State private var isShown = false
    @Environment(\.accent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Welcome to Island Companion").font(.system(size: 18, weight: .semibold))
                    Text("Your day, around the notch.").font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.secondaryText)
                }
                .lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Button(action: start) {
                    Text("Get started")
                }
                .buttonStyle(.action())
            }
            .modifier(Arrival(isShown: isShown, order: 0, isStill: reduceMotion))
            HStack(spacing: 10) {
                hint("cursorarrow.rays", "Point", "at the notch for a quick look", order: 1)
                hint("cursorarrow.click", "Click", "to open the island", order: 2)
                hint("hand.draw", "Swipe", "to move between pages", order: 3)
                hint("arrow.up.left.and.arrow.down.right", "Drag", "an edge to resize it", order: 4)
            }
        }
        .frame(maxHeight: .infinity)
        .onAppear { isShown = true }
    }

    private func hint(_ symbol: String, _ title: LocalizedStringKey, _ detail: LocalizedStringKey, order: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Image(systemName: symbol).font(.system(size: 16, weight: .medium)).foregroundStyle(accent).frame(height: 20)
            Text(title).font(.system(size: 12.5, weight: .semibold))
            Text(detail).font(.system(size: 10.5, weight: .medium)).foregroundStyle(Theme.secondaryText).lineLimit(2)
        }
        .padding(10).frame(maxWidth: .infinity, maxHeight: 96, alignment: .leading)
        .pane(radius: Theme.innerCorner)
        .accessibilityElement(children: .combine)
        .modifier(Arrival(isShown: isShown, order: order, isStill: reduceMotion))
    }
}

/// Each part settles in just after the one before it.
private struct Arrival: ViewModifier {
    let isShown: Bool
    let order: Int
    let isStill: Bool

    func body(content: Content) -> some View {
        content
            .opacity(isShown ? 1 : 0)
            .offset(y: isShown || isStill ? 0 : 10)
            .blur(radius: isShown || isStill ? 0 : 6)
            .animation(.spring(duration: 0.5, bounce: 0).delay(0.15 + Double(order) * 0.07), value: isShown)
    }
}
