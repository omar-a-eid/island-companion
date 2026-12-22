import Foundation

struct NoteItem: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let title: String
    let modified: Date
    let isLocked: Bool
}

struct NotesApp: Sendable {
    func recent(limit: Int) async throws -> [NoteItem] {
        struct Query: Encodable { let trash: [String]; let limit: Int }
        let data = try await run("""
            const found = {};
            for (const folder of app.folders()) {
                if (input.trash.includes(folder.name())) continue;
                const notes = folder.notes, titles = notes.name(), dates = notes.modificationDate(), locks = notes.passwordProtected();
                notes.id().forEach((id, i) => found[id] = { id, title: titles[i], modified: dates[i].getTime() / 1000, isLocked: locks[i] });
            }
            JSON.stringify(Object.values(found).sort((a, b) => b.modified - a.modified).slice(0, input.limit));
            """, Query(trash: Self.trashNames, limit: limit))
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try decoder.decode([NoteItem].self, from: data)
    }

    func add(_ text: String) async throws {
        _ = try await run("app.make({ new: 'note', withProperties: { body: input } }); ''", Self.html(text))
    }

    func show(_ id: String) async throws {
        _ = try await run("app.notes.byId(input).show(); app.activate(); ''", id)
    }

    static func html(_ text: String) -> String {
        text.replacing("&", with: "&amp;").replacing("<", with: "&lt;").replacing(">", with: "&gt;")
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { "<div>\($0.isEmpty ? "<br>" : $0)</div>" }
            .joined()
    }

    /// The trash folder is only recognisable by name, which Notes translates.
    static let trashNames: [String] = {
        let key = "Recently Deleted"
        let table = URL(filePath: "/System/Library/PrivateFrameworks/NotesShared.framework/Resources/Localizable.loctable")
        let languages = (try? Data(contentsOf: table)).flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) } as? [String: Any]
        let names = (languages ?? [:]).values.compactMap { ($0 as? [String: Any])?[key] as? String }
        return Array(Set(names + [key]))
    }()

    private func run(_ script: String, _ input: some Encodable & Sendable) async throws -> Data {
        try await ScriptRunner.run("const app = Application('Notes');\n" + script, input: input)
    }
}
