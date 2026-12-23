import SwiftUI

struct NotesView: View {
    let store: NotesStore
    let pins: PinStore
    @Binding var draft: String

    var body: some View {
        if store.access == .granted {
            VStack(spacing: 10) {
                EntryField(prompt: "Write a note and press Return", text: $draft, submit: add)
                if store.hasFailed { FailureNote(text: "Notes did not answer") }
                if store.notes.isEmpty {
                    EmptyMessage(text: "No notes yet")
                } else {
                    ScrollView {
                        LazyVStack(spacing: 2) { ForEach(store.notes) { row($0) } }
                    }
                    .scrollIndicators(.never)
                }
            }
        } else {
            AccessPrompt(message: "Show your Notes here", access: store.access, settingsPane: "Privacy_Automation", connect: store.connect)
        }
    }

    private func row(_ note: NoteItem) -> some View {
        HStack(spacing: 0) {
            Button { Task { await store.show(note) } } label: {
                HStack {
                    Image(systemName: note.isLocked ? "lock.fill" : "note.text").font(.system(size: 12)).foregroundStyle(Theme.secondaryText).frame(width: 22)
                    Text(note.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
                    Spacer(minLength: 8)
                    Text(DayTime.label(note.modified, isAllDay: false)).font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.secondaryText)
                }
                .frame(maxHeight: .infinity)
            }
            .buttonStyle(PressableStyle())
            .help("Open in Notes")
            PinButton(pin: Pin(note), pins: pins).padding(.leading, 6)
        }
        .padding(.horizontal, 8)
        .frame(height: 30)
    }

    private func add() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        Task { if await !store.add(text), draft.isEmpty { draft = text } }
    }
}
