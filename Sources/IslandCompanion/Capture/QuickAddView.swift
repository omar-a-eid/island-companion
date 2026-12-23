import KeyboardShortcuts
import SwiftUI

extension KeyboardShortcuts.Name {
    static let quickAdd = Self("quickAdd")
}

struct QuickAddView: View {
    let stores: Stores
    @Binding var text: String
    let close: () -> Void
    @State private var chosen: QuickEntry.Kind?
    @State private var hasFailed = false
    @State private var isSaving = false
    @FocusState private var isFocused: Bool
    @Environment(\.accent) private var accent

    private var entry: QuickEntry { QuickEntry(text, as: chosen) }

    var body: some View {
        VStack(spacing: 12) {
            EntryField(prompt: "Call Ali tomorrow 3pm", text: $text, submit: save)
                .focused($isFocused)
                .disabled(isSaving)
            HStack(spacing: 6) { ForEach(QuickEntry.Kind.allCases, id: \.self, content: kindButton) }
            Group {
                if hasFailed {
                    FailureNote(text: failure)
                } else {
                    Text(verbatim: entry.text.isEmpty ? String(localized: "Start with “note”, “pin” or “timer 10”, or type “question = answer”.") : entry.preview).foregroundStyle(Theme.secondaryText)
                }
            }
            .font(.system(size: 12)).lineLimit(1)
        }
        .frame(maxHeight: .infinity)
        .onAppear { isFocused = true }
        .onChange(of: text) { hasFailed = false }
    }

    private func kindButton(_ kind: QuickEntry.Kind) -> some View {
        let isSelected = entry.kind == kind
        return Button {
            chosen = kind
            isFocused = true
        } label: {
            Label(kind.title, systemImage: kind.symbol).font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isSelected ? accent : Theme.secondaryText)
                .frame(maxWidth: .infinity).frame(height: 30).pane(radius: 11, isRaised: isSelected)
        }
        .buttonStyle(PressableStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var failure: LocalizedStringKey {
        switch entry.kind {
        case .task: stores.agenda.tasksAccess == .granted ? "Reminders could not save that change" : "Connect Reminders on the Tasks page first"
        case .note: stores.notes.access == .granted ? "Notes could not save that" : "Connect Notes on the Notes page first"
        case .card: "That card is already here, or has no answer"
        case .timer: "Start with the minutes, such as 12 tea"
        case .pin: "Type something to pin"
        }
    }

    private func save() {
        guard !entry.text.isEmpty, !isSaving else { return }
        isSaving = true
        Task {
            let isSaved = await stores.add(entry)
            isSaving = false
            guard isSaved else { return hasFailed = true }
            text = ""
            close()
        }
    }
}

extension QuickEntry {
    /// How the text was understood, before it is added.
    @MainActor var preview: String {
        switch kind {
        case .task:
            let draft = TaskDraft(text, now: .now)
            return [draft.title, draft.due.map { DayTime.label($0, isAllDay: draft.isAllDay) }].compactMap(\.self).joined(separator: " · ")
        case .note, .pin: return text
        case .card: return Flashcard(typed: text).map { "\($0.front) → \($0.back)" } ?? String(localized: "Add a card: question = answer")
        case .timer: return Countdown.timer(typed: text, now: .now).map { "\($0.name) · \($0.end.clock(in: .current))" } ?? String(localized: "Minutes and a name: 12 tea")
        }
    }
}

extension Stores {
    func add(_ entry: QuickEntry) async -> Bool {
        switch entry.kind {
        case .task: return agenda.tasksAccess == .granted && agenda.add(TaskDraft(entry.text, now: .now))
        case .note: return notes.access == .granted ? await notes.add(entry.text) : false
        case .card: return Flashcard(typed: entry.text).map { cards.add([$0]) > 0 } ?? false
        case .timer:
            guard let countdown = Countdown.timer(typed: entry.text, now: .now) else { return false }
            timers.begin(countdown)
            return true
        case .pin:
            guard !entry.text.isEmpty else { return false }
            pins.toggle(Pin(text: entry.text))
            return true
        }
    }
}

extension QuickEntry.Kind {
    var title: LocalizedStringKey {
        switch self {
        case .task: "Task"
        case .note: "Note"
        case .card: "Card"
        case .timer: "Timer"
        case .pin: "Pin"
        }
    }

    var symbol: String {
        switch self {
        case .task: "checkmark.circle"
        case .note: "note.text"
        case .card: "rectangle.on.rectangle.angled"
        case .timer: "timer"
        case .pin: "pin"
        }
    }
}
