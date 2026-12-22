import Foundation
import Testing
@testable import IslandCompanion

@Suite struct AgendaTests {
    static let calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Dubai")!
        return calendar
    }()
    static func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }
    let now = date(22, 14)

    @Test(arguments: [
        ("Call Ali tomorrow 3pm", "Call Ali", date(23, 15)),
        ("Call Ali 15:30", "Call Ali", date(22, 15, 30)),
        ("Call Ali at 5pm", "Call Ali", date(22, 17)),
        ("اتصل بعلي الساعة ٥ م", "اتصل بعلي", date(22, 17)),
        ("اشتر ٣ كتب ٥ م", "اشتر ٣ كتب", date(22, 17)),
        ("Standup 9:15", "Standup", date(23, 9, 15)),
        ("Lunch 12 am", "Lunch", date(23, 0)),
        ("اتصل بعلي غدا 3 م", "اتصل بعلي", date(23, 15)),
        ("اجتماع ٤:٣٠ م", "اجتماع", date(22, 16, 30))
    ])
    func readsTimesInBothLanguages(input: String, title: String, due: Date) {
        let draft = TaskDraft(input, now: now, calendar: Self.calendar)
        #expect(draft.title == title)
        #expect(draft.due == due)
        #expect(!draft.isAllDay)
    }

    @Test(arguments: ["Buy 3 bags", "Room 25:00", "Pay 13pm", "Version 2"])
    func ordinaryNumbersAreNotTimes(input: String) {
        let draft = TaskDraft(input, now: now, calendar: Self.calendar)
        #expect(draft.due == nil && draft.title == input)
    }

    @Test func tomorrowAloneIsAnAllDayTaskAndABangMarksItImportant() {
        let draft = TaskDraft("!renew licence tomorrow", now: now, calendar: Self.calendar)
        #expect(draft.title == "renew licence" && draft.isImportant && draft.isAllDay)
        #expect(draft.due == Self.date(23, 0))
    }

    @Test func overdueThenImportantThenSoonest() {
        let tasks = [
            TaskItem(id: "undated", title: ""), TaskItem(id: "later", title: "", due: Self.date(24, 9)),
            TaskItem(id: "soon", title: "", due: Self.date(22, 18)), TaskItem(id: "important", title: "", isImportant: true),
            TaskItem(id: "overdue", title: "", due: Self.date(22, 9))
        ]
        #expect(tasks.sorted { TaskItem.inOrder($0, $1, now: now) }.map(\.id) == ["overdue", "important", "soon", "later", "undated"])
    }

    @Test(arguments: [
        ("Join: https://us02web.zoom.us/j/123?pwd=x", "us02web.zoom.us"), ("https://meet.google.com/abc-defg-hij", "meet.google.com"),
        ("https://zoom.us.evil.example/j/1", nil), ("http://zoom.us/j/1", nil), ("https://evilzoom.us/j/1", nil), ("Room 4", nil)
    ] as [(String, String?)])
    func onlyRealMeetingLinksGetAJoinButton(text: String, host: String?) {
        #expect(EventItem.joinURL(in: [nil, text])?.host() == host)
    }

    @Test func noteTextCannotInjectMarkup() {
        #expect(NotesApp.html("a <b> & c\n\nd") == "<div>a &lt;b&gt; &amp; c</div><div><br></div><div>d</div>")
    }

    @Test func trashFolderIsKnownInOtherLanguages() {
        #expect(Set(["Recently Deleted", "Zuletzt gelöscht"]).isSubset(of: NotesApp.trashNames))
    }
}
