import SwiftUI

/// Asks for access where the data will appear, and points to System Settings once it was refused.
struct AccessPrompt: View {
    let message: LocalizedStringKey
    let access: Access
    let settingsPane: String
    let connect: () async -> Void
    @Environment(\.openURL) private var openURL
    @Environment(\.accent) private var accent

    var body: some View {
        VStack(spacing: 8) {
            Text(message)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
            Button {
                if access == .denied {
                    URL(string: "x-apple.systempreferences:com.apple.preference.security?\(settingsPane)").map { openURL($0) }
                } else {
                    Task { await connect() }
                }
            } label: {
                Text(access == .denied ? "Open System Settings" : "Connect")
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 14)
                    .frame(height: 24)
                    .accentPill(accent)
            }
            .buttonStyle(PressableStyle())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct EmptyMessage: View {
    let text: LocalizedStringKey

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Theme.secondaryText)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct EntryField: View {
    let prompt: LocalizedStringKey
    @Binding var text: String
    let submit: () -> Void

    var body: some View {
        TextField(text: $text) { EmptyView() }
            .accessibilityLabel(prompt)
            .textFieldStyle(.plain)
            .font(.system(size: 14))
            // The system placeholder is too faint on glass.
            .overlay(alignment: .leading) {
                if text.isEmpty {
                    Text(prompt).font(.system(size: 14)).foregroundStyle(Theme.secondaryText).allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 38)
            .pane(radius: 13)
            .onSubmit(submit)
    }
}

struct FailureNote: View {
    let text: LocalizedStringKey

    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle.fill").font(.system(size: 11, weight: .medium)).foregroundStyle(.orange)
    }
}

@MainActor
enum DayTime {
    private static let day = formatter(date: .medium, time: .none)
    private static let dayAndTime = formatter(date: .medium, time: .short)

    /// "3:00 PM" today, "Tomorrow at 3:00 PM" or a date otherwise.
    static func label(_ date: Date, isAllDay: Bool) -> String {
        if isAllDay { return day.string(from: date) }
        return Calendar.current.isDateInToday(date) ? date.formatted(date: .omitted, time: .shortened) : dayAndTime.string(from: date)
    }

    private static func formatter(date: DateFormatter.Style, time: DateFormatter.Style) -> DateFormatter {
        let formatter = DateFormatter()
        (formatter.dateStyle, formatter.timeStyle, formatter.doesRelativeDateFormatting) = (date, time, true)
        return formatter
    }
}
