import AppKit
import Observation
import os

/// Points at a file where it is; the shelf never copies, moves or deletes files.
struct ShelfItem: Codable, Equatable, Identifiable {
    let id: UUID
    let bookmark: Data
    let url: URL

    init(_ url: URL) throws {
        (id, self.url) = (UUID(), url)
        bookmark = try url.bookmarkData()
    }

    private init(id: UUID, bookmark: Data, url: URL) { (self.id, self.bookmark, self.url) = (id, bookmark, url) }

    private var isOnMissingDisk: Bool {
        let parts = url.pathComponents
        return parts.count > 3 && parts[1] == "Volumes" && !FileManager.default.fileExists(atPath: "/Volumes/\(parts[2])")
    }

    /// Follows the file after it was renamed or moved; nil once it is gone. A file on an unplugged disk is only away.
    func resolved() -> ShelfItem? {
        if isOnMissingDisk { return self }
        var isStale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark, options: .withoutUI, bookmarkDataIsStale: &isStale),
              (try? url.checkResourceIsReachable()) == true else { return nil }
        return ShelfItem(id: id, bookmark: isStale ? (try? url.bookmarkData()) ?? bookmark : bookmark, url: url)
    }
}

@MainActor @Observable
final class ShelfStore {
    private static let logger = Logger(subsystem: "io.github.island-companion", category: "shelf")

    private(set) var items: [ShelfItem] = []
    @ObservationIgnored private let file: JSONFile<[ShelfItem]>

    init(folder: URL = AppFolder.url) {
        file = JSONFile(url: folder.appending(path: "shelf.json"))
        do {
            items = try file.load() ?? []
        } catch {
            Self.logger.error("Shelf could not be read: \(error)")
        }
        refresh()
    }

    func add(_ urls: [URL]) {
        var known = Set(items.map(\.url.standardizedFileURL))
        let new = urls.filter { $0.isFileURL && known.insert($0.standardizedFileURL).inserted }.compactMap { try? ShelfItem($0) }
        guard !new.isEmpty else { return }
        items = new + items
        save()
    }

    func remove(_ item: ShelfItem) {
        items.removeAll { $0.id == item.id }
        save()
    }

    func clear() {
        items = []
        save()
    }

    /// Drops files that no longer exist.
    func refresh() {
        let found = items.compactMap { $0.resolved() }
        guard found != items else { return }
        items = found
        save()
    }

    func open(_ item: ShelfItem) { NSWorkspace.shared.open(item.url) }

    func airDrop(_ items: [ShelfItem]) {
        let urls = items.map(\.url)
        guard let service = NSSharingService(named: .sendViaAirDrop), service.canPerform(withItems: urls) else { return }
        NSApp.activate()
        service.perform(withItems: urls)
    }

    private func save() {
        do { try file.save(items) } catch { Self.logger.error("Shelf could not be saved: \(error)") }
    }
}
