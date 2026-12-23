import SwiftUI

/// Widens the notch for a moment: what happened and what it is about on one side, how much or when on the other.
/// Over a full-screen app it drops below the notch instead, where the eye is.
struct NoticeView: View {
    let notice: Notice
    let notchSize: CGSize
    let dropsBelow: Bool
    let open: () -> Void
    @Environment(\.accent) private var accent

    private var tint: Color { notice.level.color ?? accent }

    var body: some View {
        Button(action: open) {
            Group {
                if dropsBelow {
                    HStack(spacing: 10) { symbol; TwoLines(title: notice.title, detail: notice.detail); Spacer(minLength: 8); value }
                        .padding(.horizontal, 20)
                        .padding(.top, notchSize.height)
                        .frame(maxHeight: .infinity)
                } else {
                    BesideNotch(notchWidth: notchSize.width, inset: 18) { symbol; TwoLines(title: notice.title, detail: notice.detail) } trailing: { value }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .combine)
    }

    private var symbol: some View {
        Image(systemName: notice.symbol).font(.system(size: 15, weight: .semibold)).foregroundStyle(tint)
    }

    private var value: some View {
        Text(verbatim: notice.value).font(.system(size: 13, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(tint)
    }
}
