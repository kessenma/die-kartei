//
//  ConversationQualityService.swift
//  german-ai-flashcards
//
//  Reads finished conversations and says how *well* they went, not how many there were.
//
//  This exists because the Spitze — the peak of the Lernpyramide, production, the hardest thing the
//  app teaches — was measured by counting finished chats. A count rewards showing up, which is the
//  right rule for XP and the wrong one for the summit: twenty abandoned two-turn chats would crown
//  the pyramid. Conversation *quality* is the one signal no placement quiz can shortcut, which is
//  what makes it the honest top of the structure.
//
//  Nothing is stored — this derives from `ChatConversation.summary`, which is already saved.
//  Foundation only and shared with Android (DieKarteiCore): the rules read a conversation's
//  summary. iOS's calls with its `ChatConversation`s are in ConversationQualityService+Platform.swift.
//

import Foundation

enum ConversationQualityService {

    // MARK: - Tuning

    /// A conversation shorter than this isn't a conversation. Unlike the density bar below, this
    /// number needs no calibration: it's the difference between talking and opening a screen.
    static let minimumTurns = 4

    /// Corrections per learner turn at or below which a conversation counts as well held.
    ///
    /// **Provisional.** Unlike the placement cutoffs, this one could not be set by simulation —
    /// correction density depends on the coach's own correcting behaviour, which is a real model's
    /// output on real speech and cannot be faked convincingly. `distribution(...)` exists to settle
    /// it against actual history; see Fortschritt ▸ Conversation quality for what the data says.
    static let qualityDensityBar = 0.35

    /// Well-held conversations that crown the Spitze.
    static let qualityGoal = 12

    // MARK: - Per conversation

    /// Corrections per learner turn, or nil when the conversation is too short to judge.
    static func density(_ summary: ConversationSummary?) -> Double? {
        guard let summary, summary.turnCount >= minimumTurns else { return nil }
        return Double(summary.correctionCount) / Double(summary.turnCount)
    }

    /// Long enough to count, and held without being corrected on most turns.
    static func isWellHeld(_ summary: ConversationSummary?) -> Bool {
        guard let density = density(summary) else { return false }
        return density <= qualityDensityBar
    }

    static func wellHeldCount(_ summaries: [ConversationSummary?]) -> Int {
        summaries.filter { isWellHeld($0) }.count
    }

    // MARK: - Distribution

    /// What the learner's own history actually looks like — the measurement that settles the bar.
    struct Distribution {
        var total: Int
        var judged: Int
        var tooShort: Int
        var median: Double?
        var lowerQuartile: Double?
        var upperQuartile: Double?
        /// How many conversations would count at each candidate bar.
        var clearing: [(bar: Double, count: Int)]

        var isEmpty: Bool { judged == 0 }
    }

    static let candidateBars: [Double] = [0.15, 0.25, 0.35, 0.50, 0.75]

    /// One entry per conversation, nil where it has no summary.
    static func distribution(_ summaries: [ConversationSummary?]) -> Distribution {
        let densities = summaries.compactMap { density($0) }.sorted()
        let tooShort = summaries.filter { $0 != nil && density($0) == nil }.count

        return Distribution(
            total: summaries.count,
            judged: densities.count,
            tooShort: tooShort,
            median: quantile(densities, 0.5),
            lowerQuartile: quantile(densities, 0.25),
            upperQuartile: quantile(densities, 0.75),
            clearing: candidateBars.map { bar in
                (bar, densities.filter { $0 <= bar }.count)
            }
        )
    }

    private static func quantile(_ sorted: [Double], _ q: Double) -> Double? {
        guard !sorted.isEmpty else { return nil }
        let position = q * Double(sorted.count - 1)
        let lower = Int(position.rounded(.down))
        let upper = Int(position.rounded(.up))
        guard upper < sorted.count else { return sorted[lower] }
        let weight = position - Double(lower)
        return sorted[lower] * (1 - weight) + sorted[upper] * weight
    }
}
