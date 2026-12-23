import SwiftUI

struct SearchView: View {
    let stores: Stores
    @Bindable var model: IslandModel
    @State private var selected = 0
    @State private var hasFailed = false
    @State private var isSaving = false
    @FocusState private var isFocused: Bool
    @Environment(\.accent) private var accent

    private var results: [IslandSearch.Result] {
        IslandSearch(
            tasks: stores.agenda.tasks, events: stores.agenda.upcoming(at: .now), notes: stores.notes.notes, cards: stores.cards.cards, canPlay: stores.music.isOn, canAsk: stores.ask.hasKey && !stores.ask.isAsking
        ).results(for: model.query)
    }

    var body: some View {
        let results = results
        VStack(spacing: 8) {
            EntryField(prompt: "Find anything, or type something to add", text: $model.query) { choose(selected, from: results) }
                .focused($isFocused)
                .disabled(isSaving)
                .onKeyPress(.downArrow) { move(1, in: results) }
                .onKeyPress(.upArrow) { move(-1, in: results) }
            if hasFailed { FailureNote(text: "That could not be added. Its page may need connecting first.") }
            if results.isEmpty {
                EmptyMessage(text: "Pages, tasks, events, notes and cards")
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 2) {
                            ForEach(Array(results.enumerated()), id: \.element.id) { index, result in
                                row(result, isSelected: index == selected) { choose(index, from: results) }
                            }
                        }
                    }
                    .scrollIndicators(.never)
                    .onChange(of: selected) { _, index in if results.indices.contains(index) { proxy.scrollTo(results[index].id) } }
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .onAppear { isFocused = true }
        .onChange(of: model.query) { (selected, hasFailed) = (0, false) }
    }

    private func move(_ step: Int, in results: [IslandSearch.Result]) -> KeyPress.Result {
        guard !results.isEmpty else { return .ignored }
        selected = min(max(selected + step, 0), results.count - 1)
        return .handled
    }

    private func choose(_ index: Int, from results: [IslandSearch.Result]) {
        guard results.indices.contains(index), !isSaving else { return }
        switch results[index] {
        case .page(let page): model.open(page)
        case .task: model.open(.tasks)
        case .event: model.open(.calendar)
        case .card: model.open(.cards)
        case .note(let note):
            Task { await stores.notes.show(note) }
            model.collapse()
        case .play(let song):
            stores.music.search(song)
            model.browse()
        case .ask(let question):
            stores.ask.ask(question)
            model.open(.claude)
        case .add(let entry):
            isSaving = true
            Task {
                let isSaved = await stores.add(entry)
                isSaving = false
                guard isSaved else { return hasFailed = true }
                model.collapse()
            }
        }
    }

    private func row(_ result: IslandSearch.Result, isSelected: Bool, action: @escaping () -> Void) -> some View {
        let (symbol, title, detail) = label(result)
        return Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol).font(.system(size: 11, weight: .semibold)).foregroundStyle(accent).frame(width: 18)
                Text(verbatim: title).font(.system(size: 12.5, weight: .medium))
                Spacer(minLength: 6)
                Text(verbatim: detail).font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.secondaryText)
            }
            .lineLimit(1).padding(.horizontal, 10).frame(height: 28)
            .background(.white.opacity(isSelected ? 0.13 : 0), in: .rect(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func label(_ result: IslandSearch.Result) -> (symbol: String, title: String, detail: String) {
        switch result {
        case .page(let page): (page.symbol, page.title, page.place.title)
        case .task(let task): (IslandTab.tasks.symbol, task.title, task.due.map { DayTime.label($0, isAllDay: task.isAllDay) } ?? "")
        case .event(let event): (IslandTab.calendar.symbol, event.title, DayTime.label(event.start, isAllDay: event.isAllDay))
        case .note(let note): (IslandTab.notes.symbol, note.title, String(localized: "Open in Notes"))
        case .card(let card): (IslandTab.cards.symbol, card.front, card.deck)
        case .add(let entry): ("plus.circle.fill", entry.preview, String(localized: "Add"))
        case .play(let song): (IslandTab.nowPlaying.symbol, song, stores.music.site.name)
        case .ask(let question): (IslandTab.claude.symbol, question, String(localized: "Ask Claude"))
        }
    }
}
