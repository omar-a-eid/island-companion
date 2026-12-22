import SwiftUI

struct AssistantSettings: View {
    @Bindable var connector: ConnectorStore
    let ask: AskStore
    @State private var key = ""
    @State private var isRejected = false

    private static let plugin = "claude plugin marketplace add omar-a-eid/island-companion && claude plugin install island-companion@island-companion"
    private static let codex = "codex mcp add island-companion -- \"$HOME/Library/Application Support/Island Companion/connector\" mcp"
    private static var desktop: String {
        "{ \"mcpServers\": { \"island-companion\": { \"command\": \"\(Bridge.link.path)\", \"args\": [\"mcp\"] } } }"
    }

    var body: some View {
        Form {
            Section {
                Toggle("Let AI assistants on this Mac connect", isOn: $connector.isOn)
                if connector.hasFailed { Text("The connector could not start.").foregroundStyle(.red) }
                if connector.isOn {
                    command("Claude Code", "Paste in Terminal. Adds the tools, session status and flashcards from study material.", Self.plugin)
                    command("Codex", "Paste in Terminal.", Self.codex)
                    command("Claude Desktop", "Add to its file under Settings > Developer > Edit Config.", Self.desktop)
                }
            } footer: {
                note("They can read your tasks, events, note titles and flashcards, add new ones, start timers and mark tasks as done. They can't delete anything. What an assistant reads goes to the company that runs it.")
            }
            Section {
                if ask.hasKey {
                    LabeledContent("Claude API key") { Button("Remove", role: .destructive, action: ask.deleteKey) }
                } else {
                    SecureField("Claude API key", text: $key).onSubmit(save)
                    Button("Save", action: save).disabled(key.isEmpty)
                    if isRejected { Text("That is not a Claude API key. It starts with sk-ant-.").foregroundStyle(.red) }
                    Link("Create a key in the Claude Console", destination: URL(string: "https://platform.claude.com/settings/keys")!)
                }
            } header: {
                Text("Ask Claude")
            } footer: {
                note("Your questions go to Anthropic, which charges your API account for them; this is separate from a Claude subscription. The key stays in this Mac's keychain.")
            }
        }
        .formStyle(.grouped)
    }

    private func save() {
        isRejected = !ask.saveKey(key)
        key = ""
    }

    private func command(_ name: LocalizedStringKey, _ hint: LocalizedStringKey, _ text: String) -> some View {
        LabeledContent {
            Button("Copy") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
            }
        } label: {
            Text(name)
            Text(hint)
        }
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        Text(text).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
    }
}
