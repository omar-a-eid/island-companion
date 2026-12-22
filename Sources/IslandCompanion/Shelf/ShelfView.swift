import SwiftUI

struct ShelfView: View {
    let shelf: ShelfStore
    let clipboard: ClipboardStore
    @Binding var search: String
    @State private var copied: Clip.ID?
    @Environment(\.accent) private var accent
    @Environment(\.openURL) private var openURL

    var body: some View {
        HStack(spacing: 10) {
            files
            clips
        }
        .onAppear(perform: shelf.refresh)
    }

    // MARK: Files

    private var files: some View {
        VStack(alignment: .leading, spacing: 8) {
            header("Files", "tray") {
                if !shelf.items.isEmpty {
                    IconButton(title: "AirDrop all", symbol: "dot.radiowaves.left.and.right") { shelf.airDrop(shelf.items) }
                    IconButton(title: "Clear the shelf", symbol: "xmark", action: shelf.clear)
                }
            }
            if shelf.items.isEmpty {
                EmptyMessage(text: "Drag files to the notch to keep them here.").multilineTextAlignment(.center)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 68), spacing: 4)], spacing: 4) {
                        ForEach(shelf.items) { FileTile(item: $0, shelf: shelf) }
                    }
                }
                .scrollIndicators(.never)
            }
        }
        .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .pane(radius: Theme.innerCorner)
    }

    // MARK: Clipboard

    private var clips: some View {
        VStack(alignment: .leading, spacing: 8) {
            header("Clipboard", "doc.on.clipboard") {
                if !clipboard.clips.isEmpty { IconButton(title: "Clear the clipboard history", symbol: "xmark", action: clipboard.clear) }
                if clipboard.access != .off { IconButton(title: "Turn off", symbol: "power") { clipboard.isOn = false } }
            }
            switch clipboard.access {
            case .off:
                prompt("Keep the last 30 texts you copy. They stay in this Mac's memory and are gone when the app quits. Copies marked private by password managers are skipped.", button: "Turn on") { clipboard.isOn = true }
            case .needsPermission:
                prompt("Allow Island Companion under Paste from Other Apps in System Settings.", button: "Open System Settings") {
                    URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Pasteboard").map { openURL($0) }
                }
            case .on: list
            }
        }
        .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .pane(radius: Theme.innerCorner)
    }

    @ViewBuilder private var list: some View {
        let found = search.isEmpty ? clipboard.clips : clipboard.clips.filter { $0.text.localizedStandardContains(search) }
        if clipboard.clips.isEmpty {
            EmptyMessage(text: "What you copy will appear here.")
        } else {
            TextField(text: $search) { Text("Search") }.textFieldStyle(.plain).font(.system(size: 12))
                .padding(.horizontal, 10).frame(height: 24).background(.white.opacity(0.08), in: .capsule)
            ScrollView {
                LazyVStack(spacing: 2) { ForEach(found) { row($0) } }
            }
            .scrollIndicators(.never)
        }
    }

    private func row(_ clip: Clip) -> some View {
        Button {
            clipboard.copy(clip)
            copied = clip.id
        } label: {
            HStack(spacing: 6) {
                Text(verbatim: clip.text.prefix(200).split(whereSeparator: \.isWhitespace).joined(separator: " ")).font(.system(size: 12)).lineLimit(1)
                Spacer(minLength: 0)
                if copied == clip.id { Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(accent) }
            }
            .padding(.horizontal, 8).frame(height: 26)
            .background(.white.opacity(0.05), in: .rect(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .help("Copy again")
        .contextMenu { Button("Remove") { clipboard.remove(clip) } }
    }

    private func prompt(_ text: LocalizedStringKey, button: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        VStack(spacing: 8) {
            Text(text).font(.system(size: 11)).foregroundStyle(Theme.secondaryText).multilineTextAlignment(.center).minimumScaleFactor(0.85)
            Button(action: action) { Text(button).font(.system(size: 12, weight: .semibold)).padding(.horizontal, 14).frame(height: 24).accentPill(accent) }
                .buttonStyle(PressableStyle())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func header(_ title: LocalizedStringKey, _ symbol: String, @ViewBuilder buttons: () -> some View) -> some View {
        HStack(spacing: 0) {
            Label(title, systemImage: symbol).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.secondaryText)
            Spacer(minLength: 0)
            buttons()
        }
        .frame(height: 20)
    }
}

private struct FileTile: View {
    let item: ShelfItem
    let shelf: ShelfStore
    @State private var isHovering = false

    var body: some View {
        VStack(spacing: 3) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path)).resizable().frame(width: 34, height: 34)
            Text(verbatim: item.url.lastPathComponent).font(.system(size: 10, weight: .medium)).lineLimit(1).truncationMode(.middle)
        }
        .padding(5).frame(maxWidth: .infinity)
        .background(.white.opacity(isHovering ? 0.12 : 0), in: .rect(cornerRadius: 9, style: .continuous))
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
        .onTapGesture(count: 2) { shelf.open(item) }
        .draggable(item.url)
        .help(item.url.lastPathComponent)
        .contextMenu {
            Button("Open") { shelf.open(item) }
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
            Button("AirDrop") { shelf.airDrop([item]) }
            Button("Remove from the shelf") { shelf.remove(item) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAction { shelf.open(item) }
    }
}
