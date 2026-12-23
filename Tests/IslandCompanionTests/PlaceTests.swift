import Foundation
import Testing
@testable import IslandCompanion

@MainActor @Suite struct PlaceTests {
    @Test func everyPageBelongsToExactlyOnePlaceInSwipingOrder() {
        #expect(IslandPlace.allCases.flatMap(\.pages) == IslandTab.allCases)
    }

    @Test(arguments: Notice.Kind.allCases)
    func clickingANoticeOpensItsPageEvenWhenHidden(kind: Notice.Kind) {
        let model = IslandModel()
        model.pages = [.overview]
        let notice = Notice(kind: kind, level: .normal, title: "x", value: "")
        model.show(notice)
        model.expand()
        #expect(model.tab == notice.tab)
    }

    @Test(arguments: LiveSource.allCases)
    func clickingWhatIsBesideTheNotchOpensItsPageEvenWhenHidden(source: LiveSource) {
        let model = IslandModel()
        model.pages = [.overview]
        model.expand(to: source.tab)
        #expect(model.isExpanded && model.tab == source.tab)
    }

    @Test func openingStartsAtNowUnlessSomethingIsHalfWritten() {
        let model = IslandModel()
        model.expand(to: .tasks)
        model.collapse()
        model.expand()
        #expect(model.tab == .overview)
        model.open(.tasks)
        model.draft = "half a thought"
        model.collapse()
        model.expand()
        #expect(model.tab == .tasks)
    }

    @Test func aPlaceOpensWhereItWasLeft() {
        let model = IslandModel()
        model.open(IslandPlace.plan)
        #expect(model.tab == .brief)
        model.open(.notes)
        model.open(IslandPlace.prayer)
        model.open(IslandPlace.plan)
        #expect(model.tab == .notes)
        model.open(IslandPlace.plan)
        #expect(model.tab == .brief)
        model.open(.notes)
        model.open(IslandPlace.now)
        model.pages = [.overview, .tasks]
        model.open(IslandPlace.plan)
        #expect(model.tab == .tasks)
    }

    @Test func theWelcomeStaysUntilAnsweredAndLeavesTheKeyboardAlone() async {
        let model = IslandModel()
        model.delays = .none
        var tookKeyboard = false
        model.takeKeyboard = { tookKeyboard = true }
        model.cover(with: .welcome)
        model.hoverChanged(true)
        await model.pending?.value
        model.hoverChanged(false)
        await model.pending?.value
        model.keyboardLeft()
        #expect(model.isExpanded && model.cover == .welcome && !tookKeyboard)
        model.open(.overview)
        #expect(model.cover == nil && model.isExpanded)
        model.keyboardLeft()
        #expect(!model.isExpanded)
        model.cover(with: .search)
        #expect(tookKeyboard)
    }

    @Test func searchingLeavesNothingBehindAndKeepsAHalfWrittenEntry() {
        let model = IslandModel()
        model.captured = "Call Al"
        model.cover(with: .search)
        model.query = "invoice"
        model.open(.tasks)
        model.cover(with: .add)
        #expect(model.captured == "Call Al" && model.query.isEmpty)
        model.cover(with: .search)
        model.query = "invoice"
        model.collapse()
        #expect(model.query.isEmpty)
    }

    @Test func aNewPageStartsOneFullWidthAwayWhereverItIs() {
        let model = IslandModel()
        model.reducesMotion = true
        model.open(.nowPlaying)
        #expect(model.slideWidth(to: .tasks) == model.size.width)
        model.open(.tasks)
        #expect(model.slideWidth(to: .notes) == model.size.width - IslandModel.listWidth)
        #expect(model.slideWidth(to: .prayer) == model.size.width)
    }

    @Test func theWelcomeIsShownOnce() throws {
        let suite = "welcome-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(Greeter(defaults: defaults).isFirstTime())
        #expect(!Greeter(defaults: defaults).isFirstTime())
    }
}

@MainActor @Suite struct SearchTests {
    private let search = IslandSearch(
        tasks: [TaskItem(id: "1", title: "Send the invoice"), TaskItem(id: "2", title: "Old invoice", isDone: true), TaskItem(id: "3", title: "مراجعة العقد")],
        cards: [Flashcard(front: "Capital of Oman?", back: "Muscat")])

    @Test func findsOpenThingsAndAlwaysOffersToAdd() {
        #expect(search.results(for: " INVOICE ").map(\.id) == ["task-1", "add"])
        #expect(search.results(for: "muscat").count == 2)
        #expect(search.results(for: "العقد").first?.id == "task-3")
        #expect(search.results(for: "   ").isEmpty)
    }

    @Test func findsPagesByEitherName() {
        #expect(search.results(for: IslandTab.shelf.shortTitle).first == .page(.shelf))
        #expect(search.results(for: IslandTab.tasbeeh.title).first == .page(.tasbeeh))
    }

    @Test func asksClaudeOnlyWhenItCanAnswer() {
        var search = search
        #expect(!search.results(for: "why").contains(.ask("why")))
        search.canAsk = true
        #expect(search.results(for: "why").last == .ask("why"))
    }
}
