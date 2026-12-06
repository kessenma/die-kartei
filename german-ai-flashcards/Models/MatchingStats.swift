//
//  MatchingStats.swift
//  german-ai-flashcards
//
//  Persistence for the card-matching game. Two stores:
//  - `MatchingPairStat` — one row per word pair, accumulating how often it's seen vs. missed and
//    *what it keeps getting confused with*, so the game can spot "same mistake again" and bias
//    future rounds toward tricky pairs.
//  - `MatchingRound` — one row per completed round, backing the progress strip and personal bests.
//
//  The value types the game hands up and gets back, and the rules over these rows, are in
//  MatchingStatFacts.swift (shared with the Android app).
//

import Foundation
import SwiftData

// MARK: - Per-pair cumulative stats

/// Lifetime matching stats for one German ↔ English pair, keyed by `MatchingStatsService.pairKey`.
@Model
final class MatchingPairStat {
    var key: String
    /// Display forms (German without its article — the article is stored separately).
    var german: String
    var article: String?
    var english: String

    /// Rounds this pair appeared in.
    var timesSeen: Int
    /// Rounds where the pair was involved in at least one wrong attempt.
    var timesMissed: Int
    /// Consecutive rounds matched on the first try — resets to 0 on a miss. A pair with miss
    /// history "graduates" out of the tricky list once this reaches `MatchingStatsService.graduationStreak`.
    var firstTryStreak: Int
    var lastSeenAt: Date
    var lastMissedAt: Date?

    /// Encoded `[String: Int]` — wrong English meanings the learner has paired this German word
    /// with, and how often. The max-count entry is "the same mistake" worth calling out.
    var confusionsData: Data?

    init(key: String, german: String, article: String?, english: String) {
        self.key = key
        self.german = german
        self.article = article
        self.english = english
        self.timesSeen = 0
        self.timesMissed = 0
        self.firstTryStreak = 0
        self.lastSeenAt = Date()
        self.lastMissedAt = nil
    }

    var confusions: [String: Int] {
        get {
            guard let confusionsData else { return [:] }
            return (try? JSONDecoder().decode([String: Int].self, from: confusionsData)) ?? [:]
        }
        set { confusionsData = try? JSONEncoder().encode(newValue) }
    }

    // `topConfusion`, `isTricky`, `displayGerman` and the per-round fold are shared with Android
    // (`MatchingPairStatFacts`, MatchingStatFacts.swift).
}

extension MatchingPairStat: MatchingPairStatFacts {}

// MARK: - Per-round history

/// One completed matching round — the unit of the progress strip and personal-best lookups.
@Model
final class MatchingRound {
    var date: Date
    var topic: String
    var pairCount: Int
    var firstTryCount: Int
    var durationSeconds: Int

    init(topic: String, pairCount: Int, firstTryCount: Int, durationSeconds: Int) {
        self.date = Date()
        self.topic = topic
        self.pairCount = pairCount
        self.firstTryCount = firstTryCount
        self.durationSeconds = durationSeconds
    }

    var isPerfect: Bool { firstTryCount == pairCount && pairCount > 0 }
}

extension MatchingRound: MatchingRoundTotals {}

// The round hand-off (`MatchingPairOutcome`, `MatchingRoundResult`, `MatchingRoundFeedback`) is in
// MatchingStatFacts.swift, shared with the Android app.
