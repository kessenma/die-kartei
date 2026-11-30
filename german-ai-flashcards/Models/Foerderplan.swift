//
//  Foerderplan.swift
//  german-ai-flashcards
//
//  The Förderplan's value types (docs in FoerderplanService.swift). Foundation only, so the Today
//  plan can name a running plan's task on both apps (DieKarteiCore).
//

import Foundation

nonisolated struct Foerderplan: Codable, Hashable, Sendable {
    var focusRaw: String
    var startedAt: Date
    /// The coach's struggle score when the plan began (0 solid … 1 shaky).
    var startStruggle: Double
    /// Days with the task done, as start-of-day dates. One counts per day.
    var doneDays: [Date] = []

    static let length = 10

    var focus: GrammarFocus? { GrammarFocus(rawValue: focusRaw) }
    var dayNumber: Int { min(Self.length, doneDays.count + 1) }
    var isFinished: Bool { doneDays.count >= Self.length }

    func doneToday(_ now: Date = .now) -> Bool {
        let today = Calendar.current.startOfDay(for: now)
        return doneDays.contains { Calendar.current.startOfDay(for: $0) == today }
    }

    /// What day `n` (1…10) asks: a 30-second explainer on days 1, 4 and 8, a drill round every day;
    /// day 10 is the re-check round.
    static func task(day n: Int) -> (title: String, withLesson: Bool) {
        if n == length { return ("Re-check: one round, then see how far it moved", false) }
        let lesson = [1, 4, 8].contains(n)
        return (lesson ? "The explainer, then a short round" : "A short round", lesson)
    }
}

nonisolated struct FoerderplanOutcome: Codable, Hashable, Sendable, Identifiable {
    var focusRaw: String
    var startedAt: Date
    var finishedAt: Date
    var startStruggle: Double
    var endStruggle: Double
    var id: Date { finishedAt }

    var focus: GrammarFocus? { GrammarFocus(rawValue: focusRaw) }
    var moved: Double { startStruggle - endStruggle }
}

nonisolated struct FoerderplanRecord: Codable, Hashable, Sendable {
    var current: Foerderplan?
    var history: [FoerderplanOutcome] = []
}
