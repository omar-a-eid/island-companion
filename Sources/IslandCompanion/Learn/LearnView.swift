import SwiftUI

struct LearnView: View {
    let stores: Stores
    @Binding var draft: String
    let openSettings: () -> Void
    @State private var isChoosing = false
    @State private var isFilling = false
    /// The topic the user is adding a text of their own to.
    @State private var own: Topic?
    @State private var source = ""
    @State private var hasRefused = false
    @State private var madeCard: String?
    @Environment(\.accent) private var accent

    private var store: LearnStore { stores.learn }

    var body: some View {
        Group {
            if let own { ownText(own) } else if isChoosing || store.topics.isEmpty { chooser } else if !isFilling, let tip = store.current { reading(tip) } else { filling }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .pane(radius: Theme.innerCorner)
    }

    // MARK: Reading

    private func reading(_ tip: Tip) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(verbatim: store.name(of: tip.topic)).foregroundStyle(accent)
                level(tip.level)
                if let source = tip.source { Text(verbatim: source).foregroundStyle(Theme.secondaryText).truncationMode(.middle).help(Text(verbatim: source)) }
                Spacer(minLength: 0)
                if !store.waiting.isEmpty { IconButton(title: "Get more tips", symbol: "sparkles") { isFilling = true } }
                if let topic = store.topics.first(where: { $0.id == tip.topic }), !LearnStore.canBeWritten(topic) { IconButton(title: "Add your own", symbol: "plus") { own = topic } }
                IconButton(title: "Like", symbol: store.isLiked(tip) ? "heart.fill" : "heart", isSelected: store.isLiked(tip)) { store.toggleLike(tip) }
                IconButton(title: "Make a flashcard", symbol: madeCard == tip.id ? "checkmark" : "rectangle.on.rectangle.angled", isSelected: madeCard == tip.id) { makeCard(tip) }
                IconButton(title: "Choose topics", symbol: "slider.horizontal.3") { isChoosing = true }
                IconButton(title: "Skip", symbol: "forward.end") { store.answer(tip, .skip) }
            }
            .font(.system(size: 11, weight: .semibold)).lineLimit(1)
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: tip.title).font(.system(size: 14, weight: .semibold))
                    Text(verbatim: tip.text).font(.system(size: 12.5)).foregroundStyle(.white.opacity(0.9)).textSelection(.enabled)
                    if tip.isWritten == true { Text("Written by an AI assistant. Check anything important.").font(.system(size: 10)).foregroundStyle(Theme.secondaryText) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.never)
            .id(tip.id)
            HStack(spacing: 6) {
                verdict("Too easy", tip, .easy)
                verdict("Just right", tip, .right)
                verdict("Too hard", tip, .hard)
                verdict("More of this", tip, .more)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
    }

    private func verdict(_ title: LocalizedStringKey, _ tip: Tip, _ verdict: Verdict) -> some View {
        Button { store.answer(tip, verdict) } label: { Text(title).minimumScaleFactor(0.75) }
            .buttonStyle(.action(.quiet, isCompact: true, fillsWidth: true))
    }

    private func level(_ level: Int) -> some View {
        HStack(spacing: 3) {
            ForEach(Array(Tip.levels), id: \.self) { Circle().fill(.white.opacity($0 <= level ? 0.85 : 0.25)).frame(width: 4, height: 4) }
        }
        .accessibilityElement().accessibilityLabel(Text("Level \(level) of 3"))
    }

    private func makeCard(_ tip: Tip) {
        _ = stores.cards.add([Flashcard(front: tip.title, back: tip.text, deck: store.name(of: tip.topic), source: tip.source)])
        if !stores.cards.hasFailed { madeCard = tip.id }
    }

    // MARK: Nothing left, or nothing yet

    private var filling: some View {
        VStack(spacing: 8) {
            Group {
                if store.empty.isEmpty {
                    if store.current == nil { Text("You have read everything here") } else { Text("Get more tips") }
                } else {
                    Text("Nothing about \(store.empty.map(\.name).formatted(.list(type: .and))) yet")
                }
            }
            .font(.system(size: 14, weight: .semibold)).lineLimit(1)
            Group {
                if let failure = store.failure { FailureNote(text: failure == .other ? "No new tips came. Try again." : failure.message) } else if !store.canWriteMore {
                    Text("Nothing Islamic here is written by AI. Add a text yourself, with its source.")
                } else if stores.ask.hasKey {
                    Text("Claude can write more at your level. It sends your topics and the titles you have read, and uses your API key.")
                } else {
                    Text("Ask your AI assistant to add tips to your island, or set up Ask Claude.")
                }
            }
            .font(.system(size: 11.5)).foregroundStyle(Theme.secondaryText).multilineTextAlignment(.center)
            HStack(spacing: 8) {
                if store.isWriting { ProgressView().controlSize(.small) } else if !store.canWriteMore {
                    EmptyView()
                } else if stores.ask.hasKey {
                    Button { Task { await write() } } label: { Label("Write more", systemImage: "sparkles") }.buttonStyle(.action())
                } else {
                    Button(action: openSettings) { Text("Set up") }.buttonStyle(.action())
                }
                if let topic = needsOwn { Button { own = topic } label: { Text("Add your own") }.buttonStyle(.action(store.canWriteMore ? .quiet : .main)) }
                Button { isChoosing = true } label: { Text("Topics") }.buttonStyle(.action(.quiet))
                if store.current != nil {
                    Button { isFilling = false } label: { Text("Keep reading") }.buttonStyle(.action(.quiet))
                } else if store.topics.count > store.empty.count {
                    Button(action: store.startOver) { Text("Read again") }.buttonStyle(.action(.quiet))
                }
            }
        }
        .padding(12)
    }

    /// A topic that only the user can add to, with nothing left to read.
    private var needsOwn: Topic? { store.topics.first { !LearnStore.canBeWritten($0) && store.unread($0) == 0 } }

    private func ownText(_ topic: Topic) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Text(verbatim: topic.name).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                if hasRefused { FailureNote(text: "Write the text and its source.") }
                Spacer(minLength: 0)
                Button { (own, hasRefused) = (nil, false) } label: { Text("Cancel") }.buttonStyle(.action(.quiet, isCompact: true))
                Button { addOwn(to: topic) } label: { Text("Add") }.buttonStyle(.action(isCompact: true))
            }
            EntryField(prompt: "Paste the text", text: $draft) { addOwn(to: topic) }
            EntryField(prompt: "Source, such as the book and number", text: $source) { addOwn(to: topic) }
        }
        .padding(12)
    }

    private func addOwn(to topic: Topic) {
        hasRefused = !store.addOwn(draft, source: source, to: topic)
        if !hasRefused { (draft, source, own, isFilling) = ("", "", nil, false) }
    }

    private func write() async {
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        await store.writeMore(language: Locale(identifier: "en").localizedString(forLanguageCode: code) ?? "English") { try await stores.ask.write($0) }
        if store.failure == nil { isFilling = false }
    }

    // MARK: Topics

    private var chooser: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("What do you want to learn about?").font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 8)
                if !store.topics.isEmpty { Button { (isChoosing, isFilling) = (false, !store.empty.isEmpty) } label: { Text("Done") }.buttonStyle(.action(isCompact: true)) }
            }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 80), spacing: 6)], spacing: 6) {
                    ForEach(store.choices) { topic in
                        Button { store.setOn(!topic.isOn, topic) } label: {
                            Label { Text(verbatim: topic.name).minimumScaleFactor(0.75) } icon: { Image(systemName: topic.isOn ? "checkmark" : "plus") }
                        }
                        .buttonStyle(.action(topic.isOn ? .main : .quiet, isCompact: true, fillsWidth: true))
                        .accessibilityAddTraits(topic.isOn ? .isSelected : [])
                    }
                }
            }
            .scrollIndicators(.never)
            EntryField(prompt: "Or type your own, such as photography", text: $draft) { if store.add(topicNamed: draft) { (draft, isChoosing) = ("", true) } }
        }
        .padding(12)
    }
}
