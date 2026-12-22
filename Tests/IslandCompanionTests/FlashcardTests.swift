import Foundation
import Testing
@testable import IslandCompanion

@MainActor @Suite struct FlashcardTests {
    private let folder = URL.temporaryDirectory.appending(path: "cards-\(UUID().uuidString)")
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func anAnswerMovesTheCardAndSurvivesARestart() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = FlashcardStore(folder: folder)
        #expect(store.add([Flashcard(front: "q", back: "a", added: now)]) == 1)
        let card = try #require(store.due(at: now).first)
        let waits = try Answer.allCases.map { try #require(store.wait(card, $0, at: now)) }
        #expect(waits == waits.sorted() && waits[0] < 3600 && waits[3] > 86400)
        store.answer(card, .easy, at: now)
        #expect(store.due(at: now + 3600).isEmpty)
        #expect(FlashcardStore(folder: folder).cards == store.cards)
        store.undo()
        #expect(store.due(at: now) == [card])
    }


    @Test func theImportResultGoesAwayWithTheNextAnswer() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = FlashcardStore(folder: folder), file = folder.appending(path: "cards.json")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(#"[{"q":"b","a":"c"}]"#.utf8).write(to: file)
        store.importCards(from: file)
        #expect(store.importResult == .added(1))
        store.answer(store.cards[0], .good)
        #expect(store.importResult == nil)
    }

    @Test func importingTwiceKeepsProgress() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = FlashcardStore(folder: folder)
        let cards = try CardImport.cards(from: Data(#"[{"id":"x-1","q":"س؟","a":"ج","concept":"C"},{"q":"b","a":"c"}]"#.utf8))
        #expect(cards.map(\.deck) == ["C", ""] && cards[0].id == "x-1")
        #expect(store.add(cards) == 2)
        store.answer(store.cards[0], .good, at: now)
        let progress = store.cards
        #expect(store.add(cards) == 0 && store.cards == progress)
    }

    @Test func readsAnkiText() throws {
        let text = "#separator:tab\n#html:true\n#guid column:1\n#deck column:3\n#tags column:6\ng1\t\"a \"\"b\"\"\nline\"\tGeo::Gulf\tMuscat<br>&amp;lt; <b>x</b>\textra\ttag\ng2\tonly front\tGeo\t\t\t\n"
        let cards = try CardImport.cards(from: Data(text.utf8))
        #expect(cards.count == 1)
        #expect(cards[0].id == "anki-g1" && cards[0].deck == "Geo::Gulf")
        #expect(cards[0].front == "a \"b\"\nline" && cards[0].back == "Muscat\n&lt; x")
    }

    @Test func rejectsWhatIsNotCards() {
        #expect(throws: (any Error).self) { try CardImport.cards(from: Data([0xFF, 0xD8, 0xFF])) }
        #expect(throws: (any Error).self) { try CardImport.cards(from: Data("hello".utf8)) }
        #expect(Flashcard(typed: "no answer =") == nil)
        #expect(Flashcard(typed: "2 + 2 = 4 = four")?.back == "4 = four")
    }

    @Test func aDamagedFileIsKeptAside() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("{broken".utf8).write(to: folder.appending(path: "flashcards.json"))
        let store = FlashcardStore(folder: folder)
        #expect(store.hasFailed)
        #expect(store.add([Flashcard(front: "q", back: "a")]) == 1)
        let kept = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).first { $0.lastPathComponent.contains("unreadable") }
        #expect(try Data(contentsOf: #require(kept)) == Data("{broken".utf8))
    }
}
