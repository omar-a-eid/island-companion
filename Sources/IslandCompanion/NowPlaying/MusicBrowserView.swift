import SwiftUI

struct MusicBrowserView: View {
    let browser: MusicBrowser
    let showPlayer: () -> Void
    @State private var query = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                IconButton(title: "Previous page", symbol: "chevron.backward", action: browser.goBack).disabled(!browser.canGoBack)
                EntryField(prompt: "Search for a song", text: $query) { browser.search(query) }.focused($isFocused)
                Picker("Music site", selection: Binding { browser.site } set: { browser.choose($0, searching: query) }) {
                    ForEach(MusicSite.allCases) { Text(verbatim: $0.name).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
                IconButton(title: "Back to the player", symbol: "play.circle", action: showPlayer)
                IconButton(title: "Stop and close the site", symbol: "xmark") {
                    browser.close()
                    showPlayer()
                }
            }
            if browser.hasFailed {
                VStack(spacing: 8) {
                    FailureNote(text: "The site could not be opened. Check your connection.")
                    Button("Try again", action: browser.retry).buttonStyle(.action())
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if browser.page != nil {
                WebPage(browser: browser).clipShape(.rect(cornerRadius: Theme.innerCorner, style: .continuous))
            } else {
                ProgressView().controlSize(.small).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear {
            browser.resume()
            isFocused = true
        }
    }
}

private struct WebPage: NSViewRepresentable {
    let browser: MusicBrowser

    func makeCoordinator() -> MusicBrowser { browser }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        browser.show(in: view)
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}

    static func dismantleNSView(_ view: NSView, coordinator: MusicBrowser) { coordinator.hide(from: view) }
}
