import AppKit
import Observation
import os

@MainActor @Observable
final class NotesStore {
    private static let logger = Logger(subsystem: "io.github.island-companion", category: "notes")
    private static let connectedKey = "notesConnected"
    private static let freshFor: TimeInterval = 20
    private static let limit = 30

    private(set) var notes: [NoteItem] = []
    private(set) var access: Access
    private(set) var hasFailed = false
    @ObservationIgnored private let app = NotesApp()
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var loadedAt: Date?
    @ObservationIgnored private var isLoading = false
    /// Something changed while the list was being read.
    @ObservationIgnored private var needsReload = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        access = defaults.bool(forKey: Self.connectedKey) ? .granted : .unknown
    }

    func connect() async {
        defaults.set(true, forKey: Self.connectedKey)
        access = .granted
        await refresh(force: true)
    }

    /// Asking for notes opens the Notes app, so after the first load this waits until it is running.
    func refresh(force: Bool = false) async {
        guard access != .unknown else { return }
        guard !isLoading else { return needsReload = needsReload || force }
        if !force, let loadedAt {
            let isRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Notes").isEmpty
            guard isRunning, Date.now.timeIntervalSince(loadedAt) > Self.freshFor else { return }
        }
        isLoading = true
        defer { isLoading = false }
        repeat {
            needsReload = false
            _ = await attempt {
                notes = try await app.recent(limit: Self.limit)
                loadedAt = .now
            }
        } while needsReload
    }

    func add(_ text: String) async -> Bool {
        guard await attempt({ try await app.add(text) }) else { return false }
        await refresh(force: true)
        return true
    }

    func show(_ note: NoteItem) async { await show(id: note.id) }

    func show(id: String) async { _ = await attempt { try await app.show(id) } }

    private func attempt(_ work: () async throws -> Void) async -> Bool {
        do {
            try await work()
            (access, hasFailed) = (.granted, false)
            return true
        } catch ScriptRunner.Failure.notAllowed {
            access = .denied
        } catch {
            Self.logger.error("Notes did not answer: \(error)")
            hasFailed = true
        }
        return false
    }
}

#if DEBUG
extension NotesStore {
    func loadSample(_ notes: [NoteItem]) { (self.notes, access) = (notes, .granted) }
}
#endif
