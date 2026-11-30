//
//  ArticleGameService.swift
//  german-ai-flashcards
//
//  Question sourcing + persistence for the der/die/das game, mirroring
//  `MatchingStatsService`'s shape (stateless enum over the caller's `ModelContext`).
//
//  Sources: bundled Goethe lists, the on-device Wiktionary dictionary, the learner's saved
//  decks, words from the learner profile, and the tricky-word re-drill. `recordRound` folds a
//  finished round into per-noun stats + round history, counts it as grammar practice for the
//  streak, moves the profile's Artikel skill via `applyDrillResult`, and (optionally) feeds
//  repeat offenders to the coach so conversations start working them in.
//

import Foundation
import SwiftData

enum ArticleGameService {

    // The tuning, `deckQuestions`, `bareNoun`, the per-noun fold and the round rules live in
    // ArticleStatFacts.swift; `minQuestions`, `key(for:)`, `goetheQuestions(level:)` and the
    // sampling itself in DrillRoundSampling.swift (all shared with the Android app).

    // MARK: - Question sources

    /// Random dictionary nouns from the bundled Wiktionary database.
    static func wiktionaryQuestions(count: Int) -> [ArticleQuestion] {
        WiktionaryValidator.shared.randomNouns(count: count).map {
            ArticleQuestion(noun: $0.noun, article: $0.article, english: $0.english)
        }
    }

    /// The article-bearing nouns of one saved deck.
    static func deckQuestions(from deck: SavedDeck) -> [ArticleQuestion] {
        deckQuestions(from: deck.vocabCards)
    }

    /// Words the learner is building (from the coach's profile), resolved to nouns with an
    /// unambiguous gender via the on-device dictionary. This is how the game drills *your*
    /// words, not just lists.
    static func learnerWordQuestions(in context: ModelContext) -> [ArticleQuestion] {
        guard let profile = try? context.fetch(FetchDescriptor<LearnerProfile>()).first else { return [] }
        var seen = Set<String>()
        return profile.vocab.compactMap { touch in
            let noun = bareNoun(touch.german)
            guard !noun.isEmpty, seen.insert(key(for: noun)).inserted,
                  let hit = WiktionaryValidator.shared.nounArticle(for: noun)
            else { return nil }
            let english = touch.english.isEmpty ? (hit.english ?? "") : touch.english
            guard !english.isEmpty else { return nil }
            return ArticleQuestion(noun: noun, article: hit.article, english: english)
        }
    }

    /// Nouns currently worth re-drilling, most-missed (then most recently missed) first.
    static func trickyWords(in context: ModelContext) -> [ArticleWordStat] {
        ArticleRoundRules.tricky((try? context.fetch(FetchDescriptor<ArticleWordStat>())) ?? [])
    }

    /// A pure tricky-word round, straight from the stats rows.
    static func trickyQuestions(in context: ModelContext) -> [ArticleQuestion] {
        ArticleRoundRules.trickyQuestions((try? context.fetch(FetchDescriptor<ArticleWordStat>())) ?? [])
    }

    // MARK: - Round assembly

    /// Sample a round from a question pool. With `trickyFirst` on, up to half the round is drawn
    /// from nouns the learner keeps missing — the rest stays random so a round never turns into
    /// a pure punishment drill. Returns nil below `minQuestions`.
    static func session(
        topic: String,
        pool rawPool: [ArticleQuestion],
        count: Int,
        trickyFirst: Bool,
        in context: ModelContext
    ) -> ArticleGameSession? {
        session(topic: topic, pool: rawPool, count: count,
                trickyKeys: trickyFirst ? Set(trickyWords(in: context).map(\.key)) : nil)
    }

    // MARK: - Write: fold one finished round in

    /// Persist a completed round and return the feedback for the summary. Also counts the round
    /// toward the streak (as grammar practice), nudges the profile's Artikel skill, and — with
    /// `feedCoach` on — hands repeatedly-missed nouns to the coach's vocabulary.
    @MainActor
    static func recordRound(
        _ result: ArticleRoundResult,
        topic: String,
        feedCoach: Bool,
        in context: ModelContext
    ) -> ArticleRoundFeedback {
        guard result.questionCount > 0 else { return .empty }
        let now = Date()

        // Personal best = fastest *perfect* round for this source at this size, judged against
        // history before this round is inserted.
        var isPersonalBest = false
        if result.firstTryCount == result.questionCount {
            let count = result.questionCount
            let descriptor = FetchDescriptor<ArticleRound>(
                predicate: #Predicate { $0.topic == topic && $0.questionCount == count }
            )
            isPersonalBest = ArticleRoundRules.isPersonalBest(result, prior: (try? context.fetch(descriptor)) ?? [])
        }

        context.insert(ArticleRound(
            topic: topic,
            questionCount: result.questionCount,
            firstTryCount: result.firstTryCount,
            durationSeconds: result.durationSeconds
        ))

        // Fold each outcome into its lifetime stat row.
        var misses: [ArticleRoundFeedback.RepeatMiss] = []
        var troubleStats: [ArticleWordStat] = []
        for outcome in result.outcomes {
            var stat = fetchOrCreateStat(for: outcome, in: context)
            // Seen, streak, misses and the wrong-article tally (`ArticleWordStatFacts.fold`).
            if let miss = stat.fold(outcome, now: now) {
                misses.append(miss)
                if stat.isTricky { troubleStats.append(stat) }
            }
        }

        // Streak + coach memory: a round is grammar practice, and its score moves the
        // profile's Artikel skill exactly like a finished multiple-choice drill.
        StudyLogService.record(
            .grammar(result.questionCount), seconds: result.durationSeconds, in: context
        )
        LearnerMemoryService.applyDrillResult(
            focus: .artikel,
            correct: result.firstTryCount,
            total: result.questionCount,
            in: context
        )

        if feedCoach, !troubleStats.isEmpty {
            let words = troubleStats
                .sorted { $0.timesMissed > $1.timesMissed }
                .prefix(coachFeedCap)
                .map { (german: $0.displayGerman, english: $0.english) }
            LearnerMemoryService.noteVocabEncounters(Array(words), in: context)
        }

        try? context.save()

        misses.sort { $0.timesMissed > $1.timesMissed }
        return ArticleRoundFeedback(isPersonalBest: isPersonalBest, misses: misses)
    }

    private static func fetchOrCreateStat(
        for outcome: ArticleAnswerOutcome,
        in context: ModelContext
    ) -> ArticleWordStat {
        let statKey = key(for: outcome.noun)
        let descriptor = FetchDescriptor<ArticleWordStat>(predicate: #Predicate { $0.key == statKey })
        if let existing = (try? context.fetch(descriptor))?.first {
            return existing
        }
        let created = ArticleWordStat(
            key: statKey,
            noun: outcome.noun,
            articleRaw: outcome.article.rawValue,
            english: outcome.english
        )
        context.insert(created)
        return created
    }

    // MARK: - Manage

    /// Drop one noun's history (swipe-to-remove on the tricky list).
    static func forgetWord(_ stat: ArticleWordStat, in context: ModelContext) {
        context.delete(stat)
        try? context.save()
    }
}
