//
//  MatchingStatsService.swift
//  german-ai-flashcards
//
//  Persistence + progress logic for the card-matching game, mirroring `LearnerMemoryService`'s
//  shape (stateless enum over the caller's `ModelContext`).
//
//  - `recordRound` folds a finished round into per-pair stats + round history and returns the
//    history-aware feedback the summary shows ("3rd time you've missed this", personal best).
//  - Repeatedly-missed words optionally flow into the learner profile (`noteMatchingTrouble`),
//    so the conversation coach starts working them in and they become drillable from Coach's Notes.
//  - `trickyPairs` backs the picker's tricky-pair list and `DeckStore`'s biased sampling.
//

import Foundation
import SwiftData

enum MatchingStatsService {

    // The tuning, `pairKey`, the per-pair fold and the round rules are shared with Android
    // (MatchingStatFacts.swift).

    // MARK: - Write: fold one finished round in

    /// Persist a completed round and return the feedback for the round summary.
    /// `feedCoach` gates the learner-profile hand-off (Settings → Cards → Card Matching).
    static func recordRound(
        _ result: MatchingRoundResult,
        topic: String,
        feedCoach: Bool,
        in context: ModelContext
    ) -> MatchingRoundFeedback {
        guard result.pairCount > 0 else { return .empty }
        let now = Date()

        // Personal best = fastest *perfect* round for this deck at this board size, judged
        // against history before this round is inserted.
        var isPersonalBest = false
        if result.firstTryCount == result.pairCount {
            let pairCount = result.pairCount
            let descriptor = FetchDescriptor<MatchingRound>(
                predicate: #Predicate { $0.topic == topic && $0.pairCount == pairCount }
            )
            isPersonalBest = MatchingRoundRules.isPersonalBest(result, prior: (try? context.fetch(descriptor)) ?? [])
        }

        context.insert(MatchingRound(
            topic: topic,
            pairCount: result.pairCount,
            firstTryCount: result.firstTryCount,
            durationSeconds: result.durationSeconds
        ))

        // Fold each pair's outcome into its lifetime stat row.
        var misses: [MatchingRoundFeedback.RepeatMiss] = []
        var troubleStats: [MatchingPairStat] = []
        for outcome in result.outcomes {
            var stat = fetchOrCreateStat(for: outcome, in: context)
            // Seen, streak, misses and the confusions tally (`MatchingPairStatFacts.fold`).
            if let miss = stat.fold(outcome, now: now) {
                misses.append(miss)
                if stat.isTricky { troubleStats.append(stat) }
            }
        }

        if feedCoach, !troubleStats.isEmpty {
            let words = troubleStats
                .sorted { $0.timesMissed > $1.timesMissed }
                .prefix(coachFeedCap)
                .map { (german: $0.displayGerman, english: $0.english) }
            LearnerMemoryService.noteMatchingTrouble(Array(words), in: context)
        }

        try? context.save()

        // Most-missed first, so the summary leads with the biggest offender.
        misses.sort { $0.timesMissed > $1.timesMissed }
        return MatchingRoundFeedback(isPersonalBest: isPersonalBest, misses: misses)
    }

    private static func fetchOrCreateStat(
        for outcome: MatchingPairOutcome,
        in context: ModelContext
    ) -> MatchingPairStat {
        let key = pairKey(german: outcome.german, english: outcome.english)
        let descriptor = FetchDescriptor<MatchingPairStat>(predicate: #Predicate { $0.key == key })
        if let existing = (try? context.fetch(descriptor))?.first {
            return existing
        }
        let created = MatchingPairStat(
            key: key,
            german: outcome.german,
            article: outcome.article,
            english: outcome.english
        )
        context.insert(created)
        return created
    }

    // MARK: - Read

    /// Pairs currently worth re-drilling, most-missed (then most recently missed) first.
    static func trickyPairs(in context: ModelContext) -> [MatchingPairStat] {
        MatchingRoundRules.tricky((try? context.fetch(FetchDescriptor<MatchingPairStat>())) ?? [])
    }

    /// The pair keys `DeckStore` uses to bias round sampling toward tricky pairs.
    static func trickyPairKeys(in context: ModelContext) -> Set<String> {
        Set(trickyPairs(in: context).map(\.key))
    }

    // MARK: - Manage

    /// Drop one pair's history (swipe-to-remove on the tricky list).
    static func forgetPair(_ stat: MatchingPairStat, in context: ModelContext) {
        context.delete(stat)
        try? context.save()
    }

    /// Wipe all matching history — pair stats and round records.
    static func reset(in context: ModelContext) {
        for stat in (try? context.fetch(FetchDescriptor<MatchingPairStat>())) ?? [] {
            context.delete(stat)
        }
        for round in (try? context.fetch(FetchDescriptor<MatchingRound>())) ?? [] {
            context.delete(round)
        }
        try? context.save()
    }
}
