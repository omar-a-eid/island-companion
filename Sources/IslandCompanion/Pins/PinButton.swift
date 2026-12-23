import SwiftUI

struct PinButton: View {
    let pin: Pin
    let pins: PinStore

    var body: some View {
        let isPinned = pins.contains(pin)
        IconButton(title: isPinned ? "Unpin" : "Pin to the island", symbol: isPinned ? "pin.fill" : "pin", isSelected: isPinned) { pins.toggle(pin) }
            .opacity(isPinned ? 1 : 0.7)
    }
}
