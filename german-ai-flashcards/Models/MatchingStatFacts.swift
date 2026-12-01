//
//  MatchingStatFacts.swift
//  german-ai-flashcards
//
//  The card-matching game's round hand-off and history as the shared code reads and writes it:
//  the values the game hands up (`MatchingRoundResult`) and gets back (`MatchingRoundFeedback`),
//  one pair's lifetime stat folded one round at a time, and the rules over the round history
//  (tricky order, personal best, recent accuracy). iOS's `MatchingPairStat` (SwiftData) and
//  Android's `MatchingPairStatRecord` both adopt `MatchingPairStatFacts`, so
//  `MatchingStatsService.recordRound` and the Android store fold a round in the same way.
//  Foundation only (DieKarteiCore).
//

import Foundation

extension MatchingStatsService {
    // Tuning
    /// A pair is "tricky" once it's been missed in this many rounds…
    static let troubleMinMisses = 2
    /// …and stays tricky until matched first-try this many rounds in a row.
    static let graduationStreak = 3
    /// At most this many trouble words flow into the learner profile per round.
    static let coachFeedCap = 5

    /// Stable identity for a pair — same word with a different translation is a different pair.
    static func pairKey(german: String, english: String) -> String {
        let de = Locale(identifier: "de_DE")
        return german.lowercased(with: de).trimmingCharacters(in: .whitespaces)
            + "|" + english.lowercased().trimmingCharacters(in: .whitespaces)
    }
}

// MARK: - Round hand-off (game → persistence → summary)

/// What happened to one pair during a round, reported by `MatchingGameView` on completion.
struct MatchingPairOutcome {
    var german: String
    var article: String?
    var english: String
    /// Matched without ever being part of a wrong attempt.
    var firstTry: Bool
    /// English meanings the learner wrongly paired this German word with, this round.
    var wrongEnglishPicks: [String]
}

/// A finished round, handed up through `onComplete`.
struct MatchingRoundResult {
    var outcomes: [MatchingPairOutcome]
    var durationSeconds: Int

    var pairCount: Int { outcomes.count }
    var firstTryCount: Int { outcomes.filter(\.firstTry).count }
}

/// What persistence hands back so the round summary can show history-aware callouts.
struct MatchingRoundFeedback {
    /// A pair missed this round, enriched with its lifetime history.
    struct RepeatMiss: Identifiable {
        var displayGerman: String
        var english: String
        /// Lifetime rounds missed, including this one. `>= 2` reads as "again".
        var timesMissed: Int
        /// The wrong meaning it's most often paired with, when that's a repeating pattern.
        var repeatedConfusion: String?
        var id: String { displayGerman + "|" + english }
    }

    /// Fastest perfect round yet for this deck at this board size.
    var isPersonalBest: Bool
    var misses: [RepeatMiss]

    static let empty = MatchingRoundFeedback(isPersonalBest: false, misses: [])
}

// MARK: - Per-pair history

/// The fields one pair's lifetime stat keeps (`MatchingPairStat`).
protocol MatchingPairStatFacts {
    var key: String { get }
    /// Display form, German without its article (the article is stored separately).
    var german: String { get }
    var article: String? { get }
    var english: String { get }
    var timesSeen: Int { get set }
    var timesMissed: Int { get set }
    /// Consecutive rounds matched first-try; resets on a miss.
    var firstTryStreak: Int { get set }
    var lastSeenAt: Date { get set }
    var lastMissedAt: Date? { get set }
    /// Wrong English meanings paired with this German word, and how often.
    var confusions: [String: Int] { get set }
}

extension MatchingPairStatFacts {
    /// The wrong meaning this word gets paired with most often (nil when it's only ever been
    /// missed "anonymously", i.e. its English tile was taken by another word).
    var topConfusion: String? {
        confusions.max { $0.value == $1.value ? $0.key > $1.key : $0.value < $1.value }?.key
    }

    /// The top confusion when it repeats (paired with it at least twice): worth naming.
    var repeatedConfusion: String? {
        guard let top = topConfusion, (confusions[top] ?? 0) >= 2 else { return nil }
        return top
    }

    /// Missed repeatedly and not yet re-proven — worth re-drilling and surfacing to the learner.
    var isTricky: Bool {
        timesMissed >= MatchingStatsService.troubleMinMisses
            && firstTryStreak < MatchingStatsService.graduationStreak
    }

    /// "der See" for display, or just the word when there's no article.
    var displayGerman: String { german.withArticle(article) }

    /// Fold one pair's outcome of a finished round in. Returns the miss for the summary (with its
    /// lifetime count and, when it repeats, the meaning it keeps being paired with); nil for a
    /// first try.
    mutating func fold(_ outcome: MatchingPairOutcome, now: Date) -> MatchingRoundFeedback.RepeatMiss? {
        timesSeen += 1
        lastSeenAt = now
        if outcome.firstTry {
            firstTryStreak += 1
            return nil
        }
        timesMissed += 1
        firstTryStreak = 0
        lastMissedAt = now
        if !outcome.wrongEnglishPicks.isEmpty {
            var tally = confusions
            for pick in outcome.wrongEnglishPicks {
                tally[pick, default: 0] += 1
            }
            confusions = tally
        }
        // Only a *repeating* wrong meaning is worth calling out by name.
        let repeated = confusions.first { $0.value >= 2 && $0.key == topConfusion }?.key
        return .init(displayGerman: displayGerman, english: english,
                     timesMissed: timesMissed, repeatedConfusion: repeated)
    }
}

/// A finished round's totals (`MatchingRound`).
protocol MatchingRoundTotals {
    var topic: String { get }
    var pairCount: Int { get }
    var firstTryCount: Int { get }
    var durationSeconds: Int { get }
}

/// Rules over the matching stats and rounds, shared by both apps.
enum MatchingRoundRules {
    /// The tricky pairs, most-missed (then most recently missed) first.
    static func tricky<S: MatchingPairStatFacts>(_ stats: [S]) -> [S] {
        stats
            .filter(\.isTricky)
            .sorted {
                if $0.timesMissed != $1.timesMissed { return $0.timesMissed > $1.timesMissed }
                return ($0.lastMissedAt ?? .distantPast) > ($1.lastMissedAt ?? .distantPast)
            }
    }

    /// Personal best = the fastest *perfect* round for this deck at this board size. `prior` is
    /// the history before this round, already narrowed to the same topic and board size.
    static func isPersonalBest(_ result: MatchingRoundResult, prior: [some MatchingRoundTotals]) -> Bool {
        guard result.firstTryCount == result.pairCount else { return false }
        let priorPerfectBest = prior
            .filter { $0.firstTryCount == $0.pairCount && $0.pairCount > 0 }
            .map(\.durationSeconds)
            .min()
        return priorPerfectBest.map { result.durationSeconds < $0 } ?? true
    }

    /// First-try accuracy across the most recent rounds (newest first), as a whole percent.
    static func recentAccuracy(_ newestFirst: [some MatchingRoundTotals], last: Int = 10) -> Int? {
        let recent = newestFirst.prefix(last)
        let pairs = recent.reduce(0) { $0 + $1.pairCount }
        guard pairs > 0 else { return nil }
        let hits = recent.reduce(0) { $0 + $1.firstTryCount }
        return Int((Double(hits) / Double(pairs) * 100).rounded())
    }
}

/// One row of the Tricky Pairs list, as both apps show it.
struct MatchingTrickyRow: Identifiable {
    var key: String
    var german: String
    var article: String?
    var english: String
    var timesSeen: Int
    var timesMissed: Int
    /// The meaning it keeps being paired with, when that repeats.
    var repeatedConfusion: String?
    var lastMissedAt: Date?
    var id: String { key }

    init(_ stat: some MatchingPairStatFacts) {
        key = stat.key
        german = stat.german
        article = stat.article
        english = stat.english
        timesSeen = stat.timesSeen
        timesMissed = stat.timesMissed
        repeatedConfusion = stat.repeatedConfusion
        lastMissedAt = stat.lastMissedAt
    }
}

/// Android's stats and rounds read through the same rules as iOS's models.
extension MatchingPairStatRecord: MatchingPairStatFacts {}
extension MatchingRoundRecord: MatchingRoundTotals {}
