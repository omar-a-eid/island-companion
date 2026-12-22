import SwiftUI

/// Widens the notch for a moment: what happened and what it is about on one side, how much or when on the other.
struct NoticeView: View {
    let notice: Notice
    let notchWidth: CGFloat
    let open: () -> Void
    @Environment(\.accent) private var accent

    private var tint: Color { notice.level.color ?? accent }

    var body: some View {
        Button(action: open) {
            BesideNotch(notchWidth: notchWidth, inset: 18) {
                Image(systemName: notice.symbol).font(.system(size: 15, weight: .semibold)).foregroundStyle(tint)
                TwoLines(title: notice.title, detail: notice.detail)
            } trailing: {
                Text(verbatim: notice.value).font(.system(size: 13, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(tint)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .combine)
    }
}
