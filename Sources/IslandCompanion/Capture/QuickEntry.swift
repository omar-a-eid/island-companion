import Foundation

/// Decides what kind of thing was typed; each kind then reads its own text.
struct QuickEntry: Equatable {
    enum Kind: CaseIterable { case task, note, card, timer, pin }

    let kind: Kind
    let text: String

    /// "note ...", "timer 10 tea", "pin ..." and "question = answer" say what they are; anything else is a task.
    init(_ input: String, as chosen: Kind? = nil) {
        let input = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let note = input.prefixMatch(of: /(?:note|ملاحظة|ملاحظه)(?:\s*:\s*|\s+)(?=\S)/.ignoresCase())
        let timer = input.prefixMatch(of: /(?:timer|مؤقت)(?:\s*:\s*|\s+)(?=\d)/.ignoresCase())
        let pin = input.prefixMatch(of: /(?:pin|ثبت|ثبّت)(?:\s*:\s*|\s+)(?=\S)/.ignoresCase())
        let kind = chosen ?? (note != nil ? .note : timer != nil ? .timer : pin != nil ? .pin : input.contains(" = ") ? .card : .task)
        self.kind = kind
        let prefix = kind == .note ? note?.range : kind == .timer ? timer?.range : kind == .pin ? pin?.range : nil
        text = String(prefix.map { input[$0.upperBound...] } ?? input[...])
    }
}
