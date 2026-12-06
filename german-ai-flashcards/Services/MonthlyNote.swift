//
//  MonthlyNote.swift
//  german-ai-flashcards
//
//  The Monatsbericht's rules (roadmap item 10): what got better over about a month and what to do
//  next, from the weekly snapshots (`ProgressSnapshotStore`). Earned fill only: a blueprint
//  estimate is never reported as progress. Moved out of MonthlyNoteSection.swift so both apps
//  write the same note; Foundation only (DieKarteiCore).
//

import Foundation

nonisolated struct MonthlyNote: Equatable {
    var from: Date
    var to: Date
    var better: [String]
    var next: [String]
}

enum MonthlyNoteBuilder {
    /// The baseline must be at least this old, so the note covers about a month.
    static let minimumSpanDays = 25

    /// Nil until two snapshots are far enough apart.
    static func note(snapshots: [ProgressSnapshot], now: Date = .now) -> MonthlyNote? {
        let sorted = snapshots.filter { $0.takenAt <= now }.sorted { $0.takenAt < $1.takenAt }
        guard let latest = sorted.last else { return nil }
        let cutoff = latest.takenAt.addingTimeInterval(-Double(minimumSpanDays) * 86_400)
        // The newest snapshot at least a month back: the note covers one month, not all time.
        guard let base = sorted.last(where: { $0.takenAt <= cutoff }) else { return nil }

        var better: [String] = []
        for layer in PyramidLayerID.allCases {
            let before = base.earnedFill[layer.rawValue] ?? 0
            let after = latest.earnedFill[layer.rawValue] ?? 0
            let delta = Int(((after - before) * 100).rounded())
            if delta >= 2 { better.append("\(layer.germanTitle): +\(delta)% of the layer, earned") }
        }
        let a1 = latest.learnedA1 - base.learnedA1, a2 = latest.learnedA2 - base.learnedA2
        if a1 + a2 > 0 { better.append("\(a1 + a2) more Goethe words learned (A1 \(a1), A2 \(a2))") }
        let grammar = latest.solidCoreGrammar - base.solidCoreGrammar
        if grammar > 0 { better.append("\(grammar) more grammar point\(grammar == 1 ? "" : "s") solid") }
        let chats = latest.wellHeldConversations - base.wellHeldConversations
        if chats > 0 { better.append("\(chats) more conversation\(chats == 1 ? "" : "s") held well") }
        // Grammar that moved from shaky to solid, by the coach's weekly scores.
        if let then = base.grammarStruggle, let now = latest.grammarStruggle {
            let steadied = then.compactMap { key, value -> String? in
                guard value >= GrammarSkill.shakyThreshold, let current = now[key], current < GrammarSkill.shakyThreshold,
                      let focus = GrammarFocus(rawValue: key) else { return nil }
                return focus.germanLabel
            }.sorted()
            if !steadied.isEmpty { better.append("No longer shaky: " + steadied.joined(separator: ", ")) }
        }
        let xp = latest.totalXP - base.totalXP
        if xp > 0 { better.append("\(xp) XP this month") }

        var next: [String] = []
        if let shaky = latest.grammarStruggle?
            .filter({ $0.value >= GrammarSkill.shakyThreshold })
            .max(by: { $0.value < $1.value }),
           let focus = GrammarFocus(rawValue: shaky.key) {
            next.append("Practise \(focus.germanLabel): it is still the shakiest grammar point.")
        }
        if let layer = PyramidLayerID.allCases.first(where: { (latest.earnedFill[$0.rawValue] ?? 0) < 0.95 }) {
            next.append("Keep building \(layer.germanTitle), the lowest layer not yet full.")
        }
        if better.isEmpty {
            next.append("A quiet month. Ten minutes a day is enough to move again.")
        }
        return MonthlyNote(from: base.takenAt, to: latest.takenAt, better: better, next: next)
    }
}
