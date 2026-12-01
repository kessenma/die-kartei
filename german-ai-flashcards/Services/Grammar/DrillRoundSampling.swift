//
//  DrillRoundSampling.swift
//  german-ai-flashcards
//
//  How the der/die/das game and the Kasus (preposition) drill draw a round from a pool, apart from
//  the SwiftData reads that find the tricky items (`ArticleGameService.session`,
//  `PrepositionService.session`), so the Android app builds its rounds by the same rule.
//

import Foundation

nonisolated enum DrillRoundSampling {
    /// Dedupe the pool by `key` (first wins), give up below `minimum`, then sample `count` items.
    /// With `trickyKeys` (the items the learner keeps missing), up to half the round is drawn from
    /// those and the rest stays random, so a round never turns into a pure punishment drill; nil
    /// samples the whole round at random.
    static func sample<Item>(
        _ rawPool: [Item],
        count: Int,
        minimum: Int,
        key: (Item) -> String,
        trickyKeys: Set<String>?
    ) -> [Item]? {
        // Callers may concatenate sources (random + tricky): dedupe, first wins.
        var seen = Set<String>()
        let pool = rawPool.filter { seen.insert(key($0)).inserted }
        guard pool.count >= minimum else { return nil }
        guard let trickyKeys else {
            return Array(pool.shuffled().prefix(count))
        }
        var tricky: [Item] = []
        var rest: [Item] = []
        for item in pool {
            if trickyKeys.contains(key(item)) { tricky.append(item) } else { rest.append(item) }
        }
        let trickyTake = Array(tricky.shuffled().prefix(count / 2))
        let restTake = Array(rest.shuffled().prefix(count - trickyTake.count))
        return (trickyTake + restTake).shuffled()
    }
}

// MARK: - The two drills' rounds

extension ArticleGameService {
    /// A round needs at least this many nouns to be worth playing.
    static let minQuestions = 4

    /// `nonisolated`: pure string work, and `SchreibblattPractice` joins on it off the actor.
    nonisolated static func key(for noun: String) -> String {
        noun.lowercased(with: Locale(identifier: "de_DE")).trimmingCharacters(in: .whitespaces)
    }

    /// All article-bearing nouns in a Goethe level, deduped.
    static func goetheQuestions(level: GoetheLevel) -> [ArticleQuestion] {
        var seen = Set<String>()
        return GoetheVocabService.entries(for: level).compactMap { entry in
            guard let article = GermanArticle(text: entry.article),
                  let english = entry.translation, !english.isEmpty,
                  seen.insert(key(for: entry.word)).inserted
            else { return nil }
            return ArticleQuestion(noun: entry.word, article: article, english: english)
        }
    }

    /// Sample a round from a question pool (`DrillRoundSampling`). Returns nil below `minQuestions`.
    static func session(
        topic: String,
        pool: [ArticleQuestion],
        count: Int,
        trickyKeys: Set<String>?
    ) -> ArticleGameSession? {
        guard let questions = DrillRoundSampling.sample(
            pool, count: count, minimum: minQuestions, key: { key(for: $0.noun) }, trickyKeys: trickyKeys
        ) else { return nil }
        return ArticleGameSession(questions: questions, topic: topic)
    }
}

extension PrepositionService {
    /// A round needs at least this many questions to be worth playing.
    static let minQuestions = 4

    /// Sample a Kasus round from a pool (`DrillRoundSampling`). Returns nil below `minQuestions`.
    /// `answerCases` is what the board will offer as buttons: pass the groups the *source* covers,
    /// so a two-group round doesn't show four cases (and a sampled round that happens to miss a
    /// group doesn't leak that by hiding its button).
    static func session(
        topic: String,
        pool: [Preposition],
        count: Int,
        trickyKeys: Set<String>?,
        answerCases: Set<PrepositionCase> = Set(PrepositionCase.allCases)
    ) -> PrepositionCaseSession? {
        guard let picked = DrillRoundSampling.sample(
            pool, count: count, minimum: minQuestions, key: { key(for: $0.word) }, trickyKeys: trickyKeys
        ) else { return nil }
        let buttons = PrepositionCase.allCases.filter { answerCases.contains($0) }
        return PrepositionCaseSession(questions: picked.map(PrepositionQuestion.init), topic: topic, answerCases: buttons)
    }
}
