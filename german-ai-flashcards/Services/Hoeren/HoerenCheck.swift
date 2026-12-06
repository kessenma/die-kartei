//
//  HoerenCheck.swift
//  german-ai-flashcards
//
//  Hör-Check (roadmap item 11): a short, fixed listening check Today offers every four weeks, so
//  the Hören stats can show how the ear moves over time. Eight numbers in sentences and three
//  dictated sentences at the learner's level, single pass. Its rounds are ordinary Hören rounds
//  tagged "check:" in `sourceRaw`; nothing here writes the learner's level or the pyramid.
//
//  The rules, shared with Android (DieKarteiCore). iOS reads its rounds from SwiftData in
//  HoerenCheck+Platform.swift; the screen is HoerenCheckView.swift.
//

import Foundation

enum HoerenCheck {
    static let tag = "check"
    static let intervalDays = 28

    /// Due for someone who uses Hören: never checked, or four weeks since the last check.
    static func isDue(hasAnyRound: Bool, lastCheck: Date?, now: Date = Date()) -> Bool {
        guard hasAnyRound else { return false }
        guard let last = lastCheck else { return true }
        return now.timeIntervalSince(last) >= Double(intervalDays) * 86_400
    }

    /// The newest check round's date among `rounds`, if any.
    static func lastCheck(among rounds: [any HoerenRoundFacts]) -> Date? {
        rounds.filter(\.isCheck).map(\.date).max()
    }

    static func level(_ declared: CEFRLevel) -> CEFRLevel {
        declared.hoerenRank > 2 ? .b1 : declared
    }
}
