//
//  PrepositionService.swift
//  german-ai-flashcards
//
//  Content loading + persistence for the preposition exercises, mirroring `ArticleGameService`'s
//  shape (stateless enum over the caller's `ModelContext`).
//
//  The bundled `prepositions.json` is the single source of truth every preposition exercise reads:
//  the Kasus drill, the flip-card reference deck, the rules sheet, and the matching round. On the
//  way back, `recordRound` folds a finished Kasus round into per-preposition stats + round history,
//  counts it as grammar practice for the streak, moves the profile's Präpositionen skill via
//  `applyDrillResult`, and (optionally) feeds repeat offenders to the coach.
//

import Foundation
import SwiftData
import SwiftUI

enum PrepositionService {

    // The tricky thresholds and the stat folding live in PrepositionStatFacts.swift, `minQuestions`
    // and the sampling in DrillRoundSampling.swift (both shared with Android).

    // MARK: - Round assembly (Kasus drill)

    /// Sample a Kasus round from a pool. With `trickyFirst` on, up to half the round is drawn from
    /// prepositions the learner keeps missing — the rest stays random so a round never turns into
    /// a pure punishment drill. Returns nil below `minQuestions`.
    /// `answerCases` is what the board will offer as buttons — pass the groups the *source*
    /// covers, so a two-group round doesn't show four cases (and a sampled round that happens to
    /// miss a group doesn't leak that by hiding its button).
    static func session(
        topic: String,
        pool rawPool: [Preposition],
        count: Int,
        trickyFirst: Bool,
        answerCases: Set<PrepositionCase> = Set(PrepositionCase.allCases),
        in context: ModelContext
    ) -> PrepositionCaseSession? {
        session(topic: topic, pool: rawPool, count: count,
                trickyKeys: trickyFirst ? Set(trickyStats(in: context).map(\.key)) : nil,
                answerCases: answerCases)
    }

    /// Prepositions currently worth re-drilling, most-missed (then most recently missed) first.
    /// Includes verb pairs (`verb:` keys); the hub and `trickyPrepositions` filter by kind.
    static func trickyStats(in context: ModelContext) -> [PrepositionStat] {
        PrepositionRoundRules.tricky((try? context.fetch(FetchDescriptor<PrepositionStat>())) ?? [])
    }

    /// A pure tricky-preposition round, resolved back to bundled content.
    static func trickyPrepositions(in context: ModelContext) -> [Preposition] {
        trickyStats(in: context).compactMap { preposition($0.word) }
    }

    // MARK: - Matching round (preposition ↔ meaning)

    /// Preposition pairs as `VocabCard`s, so the existing matching game can run a meaning-recall
    /// round with no game code of its own. `article` stays nil: these aren't nouns, so the board
    /// never implies a gender.
    static func vocabCards(
        groups: Set<PrepositionCase> = Set(PrepositionCase.allCases),
        includeAdvanced: Bool,
        limit: Int
    ) -> [VocabCard] {
        prepositions(groups: groups, includeAdvanced: includeAdvanced)
            .shuffled()
            .prefix(limit)
            .map { prep in
                VocabCard(
                    germanWord: prep.word,
                    englishTranslation: prep.meaningLine,
                    wordType: "preposition",
                    article: nil,
                    exampleSentence: prep.examples.first?.german
                )
            }
    }

    /// A ready-to-launch meaning-matching round, with the German column tinted by case so the
    /// color link built in the Kasus drill keeps paying off here. Returns nil below four pairs.
    @MainActor
    static func matchingSession(
        topic: String,
        groups: Set<PrepositionCase> = Set(PrepositionCase.allCases),
        includeAdvanced: Bool,
        limit: Int,
        colorCoded: Bool
    ) -> MatchingSession? {
        let cards = vocabCards(groups: groups, includeAdvanced: includeAdvanced, limit: limit)
        guard cards.count >= 4 else { return nil }

        var tints: [String: Color] = [:]
        var legend: [MatchingTintLegendItem] = []
        if colorCoded {
            let byWord = Dictionary(
                prepositions(groups: groups, includeAdvanced: includeAdvanced)
                    .map { (key(for: $0.word), $0.governs) },
                uniquingKeysWith: { first, _ in first }
            )
            for card in cards {
                if let group = byWord[key(for: card.germanWord)] {
                    tints[card.germanWord.lowercased()] = group.color
                }
            }
            // Only legend the groups actually on this board.
            let present = Set(cards.compactMap { byWord[key(for: $0.germanWord)] })
            legend = PrepositionCase.allCases
                .filter { present.contains($0) }
                .map { MatchingTintLegendItem(label: $0.germanLabel, color: $0.color) }
        }

        return MatchingSession(
            cards: cards,
            topic: topic,
            deckID: nil,
            subDeckLabel: "Matching · \(cards.count) pairs",
            germanTileTints: tints,
            tintLegend: legend
        )
    }

    // MARK: - Write: fold one finished round in

    /// Persist a completed Kasus round and return the feedback for the summary. Also counts the
    /// round toward the streak (as grammar practice), nudges the profile's Präpositionen skill,
    /// and — with `feedCoach` on — hands repeatedly-missed prepositions to the coach.
    ///
    /// `focus` and `keyPrefix` come from the session: a verb-pair round moves
    /// `verbenPraepositionen` and keeps its stats under `verb:` keys (VerbPrepositionService).
    @MainActor
    static func recordRound(
        _ result: PrepositionRoundResult,
        topic: String,
        feedCoach: Bool,
        focus: GrammarFocus = .praepositionen,
        keyPrefix: String = "",
        in context: ModelContext
    ) -> PrepositionRoundFeedback {
        guard result.questionCount > 0 else { return .empty }
        let now = Date()

        // Personal best = fastest *perfect* round for this source at this size, judged against
        // history before this round is inserted.
        var isPersonalBest = false
        if result.firstTryCount == result.questionCount {
            let count = result.questionCount
            let descriptor = FetchDescriptor<PrepositionRound>(
                predicate: #Predicate { $0.topic == topic && $0.questionCount == count }
            )
            isPersonalBest = PrepositionRoundRules.isPersonalBest(result, prior: (try? context.fetch(descriptor)) ?? [])
        }

        context.insert(PrepositionRound(
            topic: topic,
            questionCount: result.questionCount,
            firstTryCount: result.firstTryCount,
            durationSeconds: result.durationSeconds
        ))

        // Fold each outcome into its lifetime stat row.
        var misses: [PrepositionRoundFeedback.RepeatMiss] = []
        var troubleStats: [PrepositionStat] = []
        for outcome in result.outcomes {
            var stat = fetchOrCreateStat(for: outcome, keyPrefix: keyPrefix, in: context)
            // Seen, streak, misses and the wrong-case tally (`PrepositionStatFacts.fold`).
            if let miss = stat.fold(outcome, now: now) {
                misses.append(miss)
                if stat.isTricky { troubleStats.append(stat) }
            }
        }

        // Streak: the whole round is practice regardless of how much help was on screen. The
        // streak measures showing up, not mastery.
        StudyLogService.record(
            .grammar(result.questionCount), seconds: result.durationSeconds, in: context
        )

        // Skill: only the answers given *without* the answer on screen. In teaching mode the
        // scene carries the case color, so counting those would tell the coach a beginner
        // reading answers off a picture has mastered Präpositionen — and every downstream
        // surface (Coach's Picks, the "Needs work" flame, the Today plan, conversation
        // steering) would inherit that.
        let earned = result.unscaffolded
        if !earned.isEmpty {
            LearnerMemoryService.applyDrillResult(
                focus: focus,
                correct: earned.filter(\.firstTry).count,
                total: earned.count,
                in: context
            )
        }

        if feedCoach, !troubleStats.isEmpty {
            let words = troubleStats
                .sorted { $0.timesMissed > $1.timesMissed }
                .prefix(coachFeedCap)
                .map { (german: $0.word, english: $0.meaning) }
            LearnerMemoryService.noteVocabEncounters(Array(words), in: context)
        }

        try? context.save()

        misses.sort { $0.timesMissed > $1.timesMissed }
        return PrepositionRoundFeedback(isPersonalBest: isPersonalBest, misses: misses)
    }

    private static func fetchOrCreateStat(
        for outcome: PrepositionAnswerOutcome,
        keyPrefix: String,
        in context: ModelContext
    ) -> PrepositionStat {
        let statKey = keyPrefix + key(for: outcome.word)
        let descriptor = FetchDescriptor<PrepositionStat>(predicate: #Predicate { $0.key == statKey })
        if let existing = (try? context.fetch(descriptor))?.first {
            return existing
        }
        let created = PrepositionStat(
            key: statKey,
            word: outcome.word,
            caseRaw: outcome.governs.rawValue,
            meaning: outcome.meaning
        )
        context.insert(created)
        return created
    }

    // MARK: - Manage

    /// Drop one preposition's history.
    static func forget(_ stat: PrepositionStat, in context: ModelContext) {
        context.delete(stat)
        try? context.save()
    }
}
