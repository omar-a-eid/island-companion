import AppKit
import Foundation
import Testing
@testable import IslandCompanion

@MainActor @Suite struct ShelfTests {
    @Test func followsRenamedFilesAndForgetsDeletedOnes() throws {
        let folder = URL.temporaryDirectory.appending(path: "shelf-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let (kept, deleted) = (folder.appending(path: "عقد.txt"), folder.appending(path: "old.txt"))
        for url in [kept, deleted] { try Data("x".utf8).write(to: url) }
        let shelf = ShelfStore(folder: folder)
        shelf.add([kept, deleted, kept, URL(string: "https://example.com")!])
        shelf.add([kept])
        #expect(shelf.items.count == 2)
        try FileManager.default.moveItem(at: kept, to: folder.appending(path: "contract.txt"))
        try FileManager.default.removeItem(at: deleted)
        let restarted = ShelfStore(folder: folder)
        #expect(restarted.items.map(\.url.lastPathComponent) == ["contract.txt"])
        restarted.clear()
        #expect(FileManager.default.fileExists(atPath: folder.appending(path: "contract.txt").path))
    }

    @Test func keepsFilesOnAnUnpluggedDisk() throws {
        let folder = URL.temporaryDirectory.appending(path: "shelf-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let saved: [[String: String]] = ["/Volumes/Unplugged-\(UUID().uuidString)/plan.pdf", "/Users/nobody/gone.pdf"].map {
            ["id": UUID().uuidString, "bookmark": "", "url": URL(filePath: $0).absoluteString]
        }
        try JSONEncoder().encode(saved).write(to: folder.appending(path: "shelf.json"))
        #expect(ShelfStore(folder: folder).items.map(\.url.lastPathComponent) == ["plan.pdf"])
    }

    private func withClipboard(isOn: Bool = true, _ body: (ClipboardStore, NSPasteboard) -> Void) {
        let suite = "clips-\(UUID().uuidString)"
        let (defaults, pasteboard) = (UserDefaults(suiteName: suite)!, NSPasteboard.withUniqueName())
        defer { defaults.removePersistentDomain(forName: suite); pasteboard.releaseGlobally() }
        defaults.set(isOn, forKey: "clipboardHistory")
        body(ClipboardStore(defaults: defaults, pasteboard: pasteboard), pasteboard)
    }

    private func put(_ text: String, on pasteboard: NSPasteboard, label: String? = nil) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        if let label { pasteboard.setString("", forType: .init(label)) }
    }

    @Test(arguments: ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType", "com.agilebits.onepassword"])
    func neverKeepsWhatIsMarkedPrivate(label: String) {
        withClipboard { store, pasteboard in
            put("hunter2", on: pasteboard, label: label)
            store.check()
            #expect(store.clips.isEmpty)
            put("مرحبا", on: pasteboard)
            store.check()
            #expect(store.clips.map(\.text) == ["مرحبا"])
        }
    }

    @Test func keepsTheNewestThirtyOnce() {
        withClipboard { store, pasteboard in
            for number in 1...32 { put("\(number)", on: pasteboard); store.check() }
            put("20", on: pasteboard); store.check()
            #expect(store.clips.count == 30 && store.clips[0].text == "20" && store.clips.count { $0.text == "20" } == 1)
            store.copy(store.clips[5])
            store.check()
            #expect(pasteboard.string(forType: .string) == store.clips[0].text && store.clips.count == 30)
        }
    }

    @Test func readsNothingUntilTurnedOnAndForgetsWhenTurnedOff() {
        withClipboard(isOn: false) { store, pasteboard in
            put("a", on: pasteboard)
            store.check()
            #expect(store.clips.isEmpty && store.access == .off)
        }
        withClipboard { store, pasteboard in
            put("a", on: pasteboard)
            store.check()
            store.isOn = false
            #expect(store.clips.isEmpty && store.access == .off)
        }
    }
}
