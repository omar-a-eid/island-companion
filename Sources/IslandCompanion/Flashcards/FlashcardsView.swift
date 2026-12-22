import SwiftUI
import UniformTypeIdentifiers

struct FlashcardsView: View {
    let store: FlashcardStore
    @Binding var draft: String
    @State private var shownAnswer: Flashcard.ID?
    @State private var isConfirmingDelete = false
    @Environment(\.accent) private var accent

    var body: some View {
        TimelineView(.periodic(from: .now, by: 15)) { timeline in
            GeometryReader { proxy in page(now: timeline.date, isShort: proxy.size.height < Self.shortHeight) }
        }
        .dropDestination(for: URL.self) { urls, _ in
            urls.forEach(store.importCards)
            return !urls.isEmpty
        }
    }

    private static let shortHeight: CGFloat = 170

    /// A short island gives the whole page to the card being reviewed.
    private func page(now: Date, isShort: Bool) -> some View {
        let card = store.due(at: now).first
        return VStack(spacing: 10) {
            if let card { review(card, now: now) } else { finished(now: now) }
            if card == nil || !isShort || !draft.isEmpty {
                HStack(spacing: 8) {
                    EntryField(prompt: "Add a card: question = answer", text: $draft, submit: add)
                    IconButton(title: "Import cards", symbol: "square.and.arrow.down", action: chooseFile)
                }
            }
            if card != nil, let result = store.importResult { importMessage(result).font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.secondaryText) }
            if store.hasFailed { FailureNote(text: "Cards could not be saved") }
        }
    }

    // MARK: Review

    private func review(_ card: Flashcard, now: Date) -> some View {
        let isShown = shownAnswer == card.id
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(verbatim: card.deck).lineLimit(1)
                Spacer(minLength: 0)
                Text("\(store.due(at: now).count) due").monospacedDigit()
                if store.canUndo { IconButton(title: "Undo last answer", symbol: "arrow.uturn.backward", action: store.undo) }
                if isConfirmingDelete {
                    Button("Delete?") { store.delete(card); isConfirmingDelete = false }.buttonStyle(PressableStyle()).foregroundStyle(.red)
                } else {
                    IconButton(title: "Delete card", symbol: "trash") { isConfirmingDelete = true }
                }
            }
            .font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.secondaryText)
            .frame(height: 22)
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text(verbatim: card.front).font(.system(size: 15, weight: .semibold))
                    if isShown { Text(verbatim: card.back).font(.system(size: 14)).foregroundStyle(.white.opacity(0.85)) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
            }
            .scrollIndicators(.never)
            if isShown { answers(card, now: now) } else { showButton(card) }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxHeight: .infinity)
        .pane(radius: Theme.innerCorner)
        .onChange(of: card.id) { isConfirmingDelete = false }
    }

    private func showButton(_ card: Flashcard) -> some View {
        Button { shownAnswer = card.id } label: {
            Text("Show answer").font(.system(size: 12, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 30).accentPill(accent)
        }
        .buttonStyle(PressableStyle())
        .keyboardShortcut(draft.isEmpty ? KeyboardShortcut(.space, modifiers: []) : nil)
    }

    private func answers(_ card: Flashcard, now: Date) -> some View {
        HStack(spacing: 6) {
            ForEach(Array(Answer.allCases.enumerated()), id: \.element) { index, answer in
                Button {
                    shownAnswer = nil
                    store.answer(card, answer)
                } label: {
                    VStack(spacing: 0) {
                        Text(answer.title).font(.system(size: 12, weight: .semibold))
                        Text(verbatim: store.wait(card, answer, at: now).map(Self.short) ?? "").font(.system(size: 10, weight: .medium)).foregroundStyle(Theme.secondaryText)
                    }
                    .frame(maxWidth: .infinity).frame(height: 34).pane(radius: 11, isRaised: answer == .good)
                }
                .buttonStyle(PressableStyle())
                .keyboardShortcut(draft.isEmpty ? KeyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: []) : nil)
            }
        }
    }

    static func short(_ wait: TimeInterval) -> String {
        Duration.seconds(max(wait, 60)).formatted(.units(allowed: [.weeks, .days, .hours, .minutes], width: .narrow, maximumUnitCount: 1))
    }

    // MARK: Nothing due

    private func finished(now: Date) -> some View {
        VStack(spacing: 6) {
            Text(store.cards.isEmpty ? "No cards yet" : "All done for now").font(.system(size: 14, weight: .semibold))
            Group {
                if let result = store.importResult {
                    importMessage(result)
                } else if let next = store.nextDue(after: now) {
                    Text("Next card \(DayTime.label(next, isAllDay: false))")
                } else {
                    Text("Drop a JSON file or an Anki text export here.")
                }
            }
            .font(.system(size: 12)).foregroundStyle(Theme.secondaryText)
            if store.canUndo {
                Button("Undo last answer", action: store.undo).buttonStyle(PressableStyle()).font(.system(size: 12, weight: .semibold)).foregroundStyle(accent)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .pane(radius: Theme.innerCorner)
    }

    @ViewBuilder private func importMessage(_ result: FlashcardStore.ImportResult) -> some View {
        switch result {
        case .added(let count): Text("\(count) cards added")
        case .nothingNew: Text("Those cards are already here")
        case .failed: Text("That file could not be read as cards").foregroundStyle(.orange)
        }
    }

    private func add() {
        guard let card = Flashcard(typed: draft) else { return }
        if store.add([card]) > 0 { draft = "" }
    }

    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json, .plainText, .commaSeparatedText, .tabSeparatedText]
        NSApp.activate()
        if panel.runModal() == .OK, let url = panel.url { store.importCards(from: url) }
    }
}

private extension Answer {
    var title: LocalizedStringKey {
        switch self {
        case .again: "Again"
        case .hard: "Hard"
        case .good: "Good"
        case .easy: "Easy"
        }
    }
}
