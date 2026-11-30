//
//  PrepositionStatFacts.swift
//  german-ai-flashcards
//
//  The Kasus drill's history as the shared code reads and writes it: one preposition's (or verb
//  pair's) lifetime stat, folded one answer at a time, and the rules over the round history (tricky
//  order, personal best, recent accuracy). iOS's `PrepositionStat` (SwiftData) and Android's
//  `PrepositionStatRecord` both adopt `PrepositionStatFacts`, so `PrepositionService.recordRound`
//  and the Android store fold a round in the same way. Foundation only (DieKarteiCore).
//

import Foundation

extension PrepositionService {
    // Tuning — same thresholds as the article game, so "tricky" means the same thing app-wide.
    /// A preposition is "tricky" once it's been missed in this many rounds…
    static let troubleMinMisses = 2
    /// …and stays tricky until answered first-try this many rounds in a row.
    static let graduationStreak = 3
    /// At most this many trouble prepositions flow into the learner profile per round.
    static let coachFeedCap = 5
}

/// The fields one preposition's lifetime stat keeps (`PrepositionStat`).
protocol PrepositionStatFacts {
    var key: String { get }
    /// Display form ("außer").
    var word: String { get }
    /// The correct case's raw value ("dativ").
    var caseRaw: String { get }
    /// The English meanings as one line.
    var meaning: String { get }
    var timesSeen: Int { get set }
    var timesMissed: Int { get set }
    /// Consecutive rounds answered first-try; resets on a miss.
    var firstTryStreak: Int { get set }
    var lastSeenAt: Date { get set }
    var lastMissedAt: Date? { get set }
    /// Wrong cases picked for this preposition, and how often.
    var wrongPicks: [String: Int] { get set }
}

extension PrepositionStatFacts {
    var governs: PrepositionCase? { PrepositionCase(rawValue: caseRaw) }

    /// The wrong case this preposition keeps attracting (deterministic tie-break).
    var topWrongPick: PrepositionCase? {
        let top = wrongPicks.max { $0.value == $1.value ? $0.key > $1.key : $0.value < $1.value }?.key
        return top.flatMap(PrepositionCase.init(rawValue:))
    }

    /// Missed repeatedly and not yet re-proven — worth re-drilling.
    var isTricky: Bool {
        timesMissed >= PrepositionService.troubleMinMisses
            && firstTryStreak < PrepositionService.graduationStreak
    }

    /// Fold one answer of a finished round in. Returns the miss for the summary (with its
    /// lifetime count and, when it repeats, the wrong case they keep reaching for); nil for a
    /// first try.
    mutating func fold(_ outcome: PrepositionAnswerOutcome, now: Date) -> PrepositionRoundFeedback.RepeatMiss? {
        timesSeen += 1
        lastSeenAt = now
        if outcome.firstTry {
            firstTryStreak += 1
            return nil
        }
        timesMissed += 1
        firstTryStreak = 0
        lastMissedAt = now
        if let wrong = outcome.wrongPick {
            var picks = wrongPicks
            picks[wrong.rawValue, default: 0] += 1
            wrongPicks = picks
        }
        // Only a *repeating* wrong case is worth calling out by name.
        let repeated = topWrongPick.flatMap { top in
            (wrongPicks[top.rawValue] ?? 0) >= 2 ? top : nil
        }
        return .init(word: word, governs: outcome.governs, meaning: meaning,
                     timesMissed: timesMissed, repeatedWrongCase: repeated)
    }
}

/// Rules over the drill's stats and rounds, shared by both apps.
enum PrepositionRoundRules {
    /// The tricky ones, most-missed (then most recently missed) first.
    static func tricky<S: PrepositionStatFacts>(_ stats: [S]) -> [S] {
        stats
            .filter(\.isTricky)
            .sorted {
                if $0.timesMissed != $1.timesMissed { return $0.timesMissed > $1.timesMissed }
                return ($0.lastMissedAt ?? .distantPast) > ($1.lastMissedAt ?? .distantPast)
            }
    }

    /// Personal best = the fastest *perfect* round for this source at this size. `prior` is the
    /// history before this round, already narrowed to the same topic and round size.
    static func isPersonalBest(_ result: PrepositionRoundResult, prior: [some GrammarRoundTotals]) -> Bool {
        guard result.firstTryCount == result.questionCount else { return false }
        let priorBest = prior
            .filter { $0.firstTryCount == $0.questionCount && $0.questionCount > 0 }
            .map(\.durationSeconds)
            .min()
        return priorBest.map { result.durationSeconds < $0 } ?? true
    }

    /// First-try accuracy across the most recent rounds (newest first), as a whole percent.
    static func recentAccuracy(_ newestFirst: [some GrammarRoundTotals], last: Int = 10) -> Int? {
        let recent = newestFirst.prefix(last)
        let questions = recent.reduce(0) { $0 + $1.questionCount }
        guard questions > 0 else { return nil }
        let hits = recent.reduce(0) { $0 + $1.firstTryCount }
        return Int((Double(hits) / Double(questions) * 100).rounded())
    }
}

/// Android's stats and rounds read through the same rules as iOS's models.
extension PrepositionStatRecord: PrepositionStatFacts {}
extension PrepositionRoundRecord: GrammarRoundTotals {}
