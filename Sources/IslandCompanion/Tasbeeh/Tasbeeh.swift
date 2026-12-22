import Foundation

enum Phrase: String, Codable, CaseIterable {
    case subhanAllah, alhamdulillah, allahuAkbar, laIlahaIllaAllah, astaghfirullah, salawat, tahlil

    var arabic: String {
        switch self {
        case .subhanAllah: "سبحان الله"
        case .alhamdulillah: "الحمد لله"
        case .allahuAkbar: "الله أكبر"
        case .laIlahaIllaAllah: "لا إله إلا الله"
        case .astaghfirullah: "أستغفر الله"
        case .salawat: "اللهم صلِّ على محمد"
        case .tahlil: "لا إله إلا الله وحده لا شريك له، له الملك وله الحمد، وهو على كل شيء قدير"
        }
    }
}

enum Dhikr: Hashable, Codable {
    case afterPrayer
    case single(Phrase)

    static let all: [Dhikr] = [.afterPrayer] + Phrase.allCases.filter { $0 != .tahlil }.map(Dhikr.single)
}

enum Goal: Int, Codable, CaseIterable {
    case thirtyThree = 33, hundred = 100, open = 0
}

struct Tasbeeh: Codable, Equatable {
    struct Progress: Equatable {
        var phrase: Phrase
        var count: Int
        var goal: Int?
        var step: Int?
        var completedRounds: Int
    }

    enum Outcome { case counted, reachedGoal }

    static let afterPrayerPhrases: [Phrase] = [.subhanAllah, .alhamdulillah, .allahuAkbar, .tahlil]
    private static let afterPrayerGoal = 33
    private static let afterPrayerTotal = 100

    private(set) var dhikr = Dhikr.afterPrayer
    var goal = Goal.thirtyThree
    private var taps: [Dhikr: Int] = [:]
    private var day = ""
    private var dayTotal = 0

    var currentTaps: Int { taps[dhikr, default: 0] }

    var progress: Progress {
        let taps = currentTaps
        switch dhikr {
        case .afterPrayer:
            let step = min(taps / Self.afterPrayerGoal, Self.afterPrayerPhrases.count - 1)
            // The closing phrase is said once, so it shows the whole set reaching 100.
            let isClosing = step == Self.afterPrayerPhrases.count - 1
            return Progress(
                phrase: Self.afterPrayerPhrases[step], count: isClosing ? taps : taps - step * Self.afterPrayerGoal,
                goal: isClosing ? Self.afterPrayerTotal : Self.afterPrayerGoal, step: step, completedRounds: taps / Self.afterPrayerTotal)
        case .single(let phrase):
            guard goal != .open else {
                return Progress(phrase: phrase, count: taps, goal: nil, step: nil, completedRounds: 0)
            }
            // A finished round stays full until the next tap starts another.
            let count = taps == 0 ? 0 : (taps - 1) % goal.rawValue + 1
            return Progress(phrase: phrase, count: count, goal: goal.rawValue, step: nil, completedRounds: taps / goal.rawValue)
        }
    }

    func total(on today: String) -> Int { day == today ? dayTotal : 0 }

    mutating func count(on today: String) -> Outcome {
        let isSetFinished = dhikr == .afterPrayer && currentTaps >= Self.afterPrayerTotal
        let updated = isSetFinished ? 1 : currentTaps + 1
        taps[dhikr] = updated
        dayTotal = total(on: today) + 1
        day = today

        if dhikr == .afterPrayer, updated == Self.afterPrayerTotal { return .reachedGoal }
        let roundLength = dhikr == .afterPrayer ? Self.afterPrayerGoal : goal.rawValue
        return roundLength > 0 && updated.isMultiple(of: roundLength) ? .reachedGoal : .counted
    }

    mutating func undo(on today: String) {
        guard currentTaps > 0 else { return }
        taps[dhikr] = currentTaps - 1
        dayTotal = max(total(on: today) - 1, 0)
        day = today
    }

    mutating func reset() { taps[dhikr] = nil }

    mutating func move(by offset: Int) {
        let index = Dhikr.all.firstIndex(of: dhikr) ?? 0
        let count = Dhikr.all.count
        dhikr = Dhikr.all[((index + offset) % count + count) % count]
    }
}
