import SwiftUI

struct ClaudeView: View {
    let sessions: SessionStore
    let ask: AskStore
    let isConnected: Bool
    @Binding var draft: String
    let openSettings: () -> Void
    @Environment(\.accent) private var accent

    var body: some View {
        HStack(spacing: 10) {
            sessionList.frame(width: 190)
            conversation
        }
    }

    private var sessionList: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Claude Code", systemImage: "terminal").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.secondaryText)
            if sessions.sessions.isEmpty {
                if isConnected { EmptyMessage(text: "Sessions appear here while they work.").multilineTextAlignment(.center) } else { setUp("See when Claude Code works, waits for you or finishes.") }
            } else {
                ScrollView {
                    VStack(spacing: 4) { ForEach(sessions.sessions, content: row) }
                }
                .scrollIndicators(.never)
            }
        }
        .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .pane(radius: Theme.innerCorner)
    }

    private func row(_ session: ClaudeSession) -> some View {
        HStack(spacing: 8) {
            Image(systemName: session.symbol).font(.system(size: 11, weight: .bold)).foregroundStyle(session.state == .waiting ? .orange : accent).frame(width: 16)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: session.folder).font(.system(size: 12, weight: .semibold))
                Text(verbatim: "\(session.status) · \(session.since.clock(in: .current))").font(.system(size: 10)).foregroundStyle(Theme.secondaryText)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var conversation: some View {
        if ask.hasKey {
            VStack(spacing: 8) {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(Array(ask.messages.enumerated()), id: \.offset) { _, message in
                                Text(verbatim: message.content).font(.system(size: 13, weight: message.role == .user ? .semibold : .regular))
                                    .foregroundStyle(message.role == .user ? accent : .white).textSelection(.enabled)
                            }
                            if ask.isAsking, ask.messages.last?.role == .user { ProgressView().controlSize(.small) }
                            if let failure = ask.failure { FailureNote(text: failure.message) }
                            Color.clear.frame(height: 1).id("end")
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .scrollIndicators(.never)
                    .onChange(of: ask.messages) { proxy.scrollTo("end", anchor: .bottom) }
                }
                .padding(12).frame(maxHeight: .infinity).pane(radius: Theme.innerCorner)
                HStack(spacing: 8) {
                    EntryField(prompt: "Ask Claude", text: $draft) { if ask.ask(draft) != nil { draft = "" } }
                    if !ask.messages.isEmpty { IconButton(title: "New conversation", symbol: "square.and.pencil", action: ask.clear) }
                }
            }
        } else {
            setUp("Ask Claude short questions here with your own API key.").padding(12).frame(maxWidth: .infinity, maxHeight: .infinity).pane(radius: Theme.innerCorner)
        }
    }

    private func setUp(_ text: LocalizedStringKey) -> some View {
        VStack(spacing: 8) {
            Text(text).font(.system(size: 12)).foregroundStyle(Theme.secondaryText).multilineTextAlignment(.center)
            Button(action: openSettings) { Text("Set up").font(.system(size: 12, weight: .semibold)).padding(.horizontal, 14).frame(height: 24).accentPill(accent) }
                .buttonStyle(PressableStyle())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension AskFailure {
    var message: LocalizedStringKey {
        switch self {
        case .badKey: "Claude did not accept the API key. Check it in Settings."
        case .noCredit: "This API key has no credit left."
        case .tooMany: "Too many questions at once. Try again in a minute."
        case .busy: "Claude is busy. Try again in a minute."
        case .refused: "Claude declined to answer that."
        case .tooLong: "The answer was cut off because it is too long."
        case .offline: "The connection was lost. Try again."
        case .other: "Something went wrong. Try again."
        }
    }
}
