import Foundation
import Testing
@testable import IslandCompanion

@MainActor @Suite final class LearnTests {
    private let folder = URL.temporaryDirectory.appending(path: "learn-\(UUID().uuidString)")
    private let included = Topic.Included.allCases.flatMap { topic in
        (1...6).map { Tip(id: "\(topic)-\($0)", topic: topic.rawValue, level: ($0 + 1) / 2, title: "\(topic) \($0)", text: "x") }
    }

    deinit { try? FileManager.default.removeItem(at: folder) }

    private func store(_ topics: Topic.Included...) -> LearnStore {
        let store = LearnStore(folder: folder, included: included)
        for topic in topics { store.setOn(true, Topic(id: topic.rawValue)) }
        return store
    }

    /// Answers `count` tips and returns their topics.
    private func read(_ count: Int, _ store: LearnStore, _ verdict: (Tip) -> Verdict = { _ in .right }) -> [String] {
        (0..<count).compactMap { _ in
            guard let tip = store.current else { return nil }
            store.answer(tip, verdict(tip))
            return tip.topic
        }
    }

    @Test func everyTopicGetsItsTurn() {
        let store = store(.programming, .marketing, .productivity, .islam)
        #expect(Set(read(4, store)).count == 4)
        #expect(Set(read(4, store)).count == 4)
    }

    @Test func likedTopicsComeMoreOftenAndSkippedOnesLess() {
        let topics = read(8, store(.programming, .marketing)) { $0.topic == "programming" ? .skip : .right }
        #expect(topics.count { $0 == "marketing" } > topics.count { $0 == "programming" } && topics.contains("programming"))
    }

    @Test func theLevelFollowsTheAnswers() throws {
        let store = store(.programming)
        #expect(store.current?.level == 1)
        _ = read(2, store) { _ in .easy }
        #expect(store.current?.level == 2)
        _ = read(2, store) { _ in .hard }
        #expect(store.topics.first?.level == 1)
    }

    @Test func askingForMoreStaysOnTheTopic() {
        #expect(Set(read(3, store(.programming, .marketing)) { _ in .more }) == ["programming"])
    }

    @Test func whatWasLearnedLastsAndNothingRepeats() throws {
        let first = store(.programming)
        let tip = try #require(first.current)
        first.toggleLike(tip)
        first.answer(tip, .easy)
        let reopened = LearnStore(folder: folder, included: included)
        #expect(reopened.topics == first.topics && reopened.isLiked(tip) && reopened.current != nil && reopened.current?.id != tip.id)
        _ = read(9, reopened)
        #expect(reopened.current == nil)
        reopened.startOver()
        #expect(reopened.current != nil)
    }

    @Test func aTopicTurnedBackOnWaitsLikeTheOthers() {
        let store = store(.programming, .marketing)
        let marketing = Topic(id: "marketing")
        store.setOn(false, marketing)
        _ = read(4, store)
        store.setOn(true, marketing)
        #expect(Set(read(2, store)) == ["programming", "marketing"])
    }

    @Test func aTypedTopicIsFilledBeforeTheOthers() {
        let store = store(.programming, .marketing, .productivity)
        _ = read(3, store)
        #expect(store.waiting.isEmpty && store.add(topicNamed: " Photography ") && !store.add(topicNamed: " "))
        #expect(store.empty.map(\.name) == ["Photography"] && store.prompt(language: "English").contains("- Photography, level 1"))
    }

    @Test func onlyTheUserAddsIslamicTextsAndNamesTheSource() throws {
        let store = store()
        #expect(store.add(topicNamed: "الحديث") && store.waiting.isEmpty && !store.canWriteMore)
        let topic = try #require(store.topics.first)
        #expect(!store.addOwn("نص", source: " ", to: topic) && store.current == nil)
        #expect(store.addOwn("نص", source: "كتاب 1", to: topic))
        #expect(store.addOwn("نص آخر", source: "كتاب 1", to: topic) && store.unread(topic) == 2)
        #expect(store.current?.title == "كتاب 1" && store.current?.isWritten == nil)
    }

    @Test(arguments: ["Photography", "المدينة", "حجم الصور", "ذكريات السفر", "Durable goods"])
    func everydayTopicsAreNotMistakenForReligion(name: String) { #expect(!Religion.covers(topic: name)) }

    @Test func remindsOnceADayInTheMiddleOfIt() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let noon = Date(timeIntervalSince1970: 1_800_014_400), store = store(.marketing)
        #expect(store.notice(at: noon - 6 * 3600, calendar: calendar) == nil)
        #expect(store.notice(at: noon, calendar: calendar)?.tab == .learn)
        #expect(store.notice(at: noon + 3600, calendar: calendar) == nil)
        #expect(store.notice(at: noon + 86400, calendar: calendar) != nil)
        store.reminds = false
        #expect(store.notice(at: noon + 2 * 86400, calendar: calendar) == nil)
    }

    @Test func keepsOnlyWrittenTipsThatWereAskedFor() async {
        let store = store(.programming, .islam)
        let reply = """
            Here you go: [{"topic":"programming","level":9,"title":"New","text":"t","source":""},{"topic":"programming","level":1,"title":"programming 1","text":"known"},
            {"topic":"islam","level":1,"title":"Quote","text":"t"},{"topic":"programming","level":1,"title":"Verse","text":"قال الله"},{"topic":"Cooking","level":1,"title":"Eggs","text":"t"}]
            """
        await store.writeMore(language: "English") { prompt in
            #expect(prompt.contains("programming 1") && !prompt.contains("islam"))
            return reply
        }
        let added = store.tips.dropFirst(included.count)
        #expect(added.map(\.title) == ["New"] && added.first?.level == 3 && added.first?.isWritten == true && store.failure == nil)
        await store.writeMore(language: "English") { _ in "Sorry, no." }
        #expect(store.failure == .other)
        await store.writeMore(language: "English") { _ in throw AskFailure.noCredit }
        #expect(store.failure == .noCredit && !store.isWriting)
    }

    @Test func assistantsAddTipsButNotReligiousOnes() async throws {
        let stores = Stores(defaults: try #require(UserDefaults(suiteName: folder.lastPathComponent)), folder: folder)
        defer { UserDefaults.standard.removePersistentDomain(forName: folder.lastPathComponent) }
        let tools = IslandTools(stores: stores)
        func tip(_ topic: String, _ title: String) -> JSONValue { ["tips": [["topic": .string(topic), "level": 2, "title": .string(title), "text": "t"]]] }
        #expect(try await tools.call("add_tips", tip("Photography", "Golden hour")) == "Added 1, skipped 0.")
        #expect(stores.learn.current?.title == "Golden hour")
        for topic in ["Islam", "Hadith", "The Qur'an", "الأحاديث النبوية", "وَالْقُرْآن"] {
            await #expect(throws: ToolError.self) { try await tools.call("add_tips", tip(topic, "x")) }
        }
        await #expect(throws: ToolError.self) { try await tools.call("add_tips", tip("History", "What the hadith says")) }
        await #expect(throws: ToolError.self) { try await tools.call("add_tips", tip("Photography", "")) }
        #expect(try await tools.call("get_learning", [:])["topics"] == [["id": "Photography", "name": "Photography", "level": 1, "interest": 0, "unread": 1]])
    }
}
