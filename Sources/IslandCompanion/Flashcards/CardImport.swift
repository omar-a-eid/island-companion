import Foundation

/// Reads cards from a JSON list or from the text file Anki exports.
enum CardImport {
    enum Failure: Error { case unreadable, empty }

    private struct Entry: Decodable {
        let id: String?, q: String, a: String, deck: String?, concept: String?, source: String?
    }

    static func cards(from data: Data) throws -> [Flashcard] {
        guard var text = String(data: data, encoding: .utf8) else { throw Failure.unreadable }
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        let cards = text.drop(while: \.isWhitespace).first == "[" ? try json(Data(text.utf8)) : table(text)
        guard !cards.isEmpty else { throw Failure.empty }
        return cards
    }

    private static func json(_ data: Data) throws -> [Flashcard] {
        try JSONDecoder().decode([Entry].self, from: data).filter { !$0.q.isEmpty && !$0.a.isEmpty }.map {
            Flashcard(id: $0.id, front: $0.q, back: $0.a, deck: $0.deck ?? $0.concept ?? "", source: $0.source)
        }
    }

    // MARK: Anki text

    private static let separators: [String: Character] = ["tab": "\t", "comma": ",", "semicolon": ";", "pipe": "|", "colon": ":", "space": " "]

    private static func table(_ text: String) -> [Flashcard] {
        var headers: [String: String] = [:]
        var body = Substring(text.replacing("\r\n", with: "\n"))
        while body.first == "#", let end = body.firstIndex(of: "\n") {
            let header = body[body.index(after: body.startIndex)..<end].split(separator: ":", maxSplits: 1)
            if header.count == 2 { headers[header[0].lowercased()] = String(header[1]) }
            body = body[body.index(after: end)...]
        }
        let separator = headers["separator"].flatMap { separators[$0.lowercased()] ?? ($0.count == 1 ? $0.first : nil) } ?? "\t"
        func column(_ name: String) -> Int? { headers["\(name) column"].flatMap { Int($0) }.map { $0 - 1 } }
        let (guid, deck) = (column("guid"), column("deck"))
        let special = Set([guid, deck, column("notetype"), column("tags")].compactMap(\.self))

        return rows(body, separator).compactMap { row in
            func cell(_ index: Int?) -> String? { index.flatMap { row.indices.contains($0) ? row[$0] : nil } }
            let fields = row.enumerated().filter { !special.contains($0.offset) }.map { plain($0.element) }
            guard fields.count >= 2, !fields[0].isEmpty, !fields[1].isEmpty else { return nil }
            return Flashcard(id: cell(guid).map { "anki-\($0)" }, front: fields[0], back: fields[1], deck: cell(deck) ?? headers["deck"] ?? "")
        }
    }

    /// Quoted cells may hold separators, line breaks and doubled quotes.
    private static func rows(_ text: Substring, _ separator: Character) -> [[String]] {
        var rows: [[String]] = [], row: [String] = [], cell = "", isQuoted = false
        var index = text.startIndex
        func endRow() {
            row.append(cell)
            if row.contains(where: { !$0.isEmpty }) { rows.append(row) }
            (row, cell) = ([], "")
        }
        while index < text.endIndex {
            let character = text[index], next = text.index(after: index)
            if isQuoted {
                if character == "\"", next < text.endIndex, text[next] == "\"" {
                    cell.append("\"")
                    index = text.index(after: next)
                    continue
                }
                if character == "\"" { isQuoted = false } else { cell.append(character) }
            } else if character == "\"", cell.isEmpty {
                isQuoted = true
            } else if character == separator {
                row.append(cell)
                cell = ""
            } else if character == "\n" {
                endRow()
            } else {
                cell.append(character)
            }
            index = next
        }
        endRow()
        return rows
    }

    private static let entities = ["&nbsp;": " ", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&#39;": "'", "&amp;": "&"]

    private static func plain(_ html: String) -> String {
        var text = html.replacing(/<(?:br|\/div|\/p|\/li)\s*\/?>/.ignoresCase(), with: "\n").replacing(/<\/?[a-zA-Z][^>]*>/, with: "")
        for entity in entities.keys.sorted(by: { $0 != "&amp;" && $1 == "&amp;" }) { text = text.replacing(entity, with: entities[entity] ?? "") }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
