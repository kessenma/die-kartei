//
//  ArticleStatFacts.swift
//  german-ai-flashcards
//
//  The der/die/das game's history as the shared code reads and writes it: one noun's lifetime
//  stat, folded one answer at a time, and the rules over the round history (tricky order, personal
//  best, recent accuracy), plus the deck source and noun clean-up. iOS's `ArticleWordStat`
//  (SwiftData) and Android's `ArticleWordStatRecord` both adopt `ArticleWordStatFacts`, so
//  `ArticleGameService.recordRound` and the Android store fold a round in the same way.
//  Foundation only (DieKarteiCore).
//

import Foundation

extension ArticleGameService {
    // Tuning
    /// A noun is "tricky" once it's been missed in this many rounds…
    static let troubleMinMisses = 2
    /// …and stays tricky until answered first-try this many rounds in a row.
    static let graduationStreak = 3
    /// At most this many trouble nouns flow into the learner profile per round.
    static let coachFeedCap = 5

    /// The article-bearing nouns of a deck's cards.
    static func deckQuestions(from cards: [VocabCard]) -> [ArticleQuestion] {
        var seen = Set<String>()
        return cards.compactMap { card in
            // A phrase has no article to guess, even one an older save split off it.
            guard !CardKind.isPhrase(germanWord: card.germanWord, article: card.article, wordType: card.wordType),
                  let article = GermanArticle(text: card.article) else { return nil }
            // Strip a baked-in article ("die Gabel" stored as the word on older cards).
            let noun = bareNoun(card.germanWord)
            guard !noun.isEmpty, !card.englishTranslation.isEmpty,
                  seen.insert(key(for: noun)).inserted
            else { return nil }
            return ArticleQuestion(noun: noun, article: article, english: card.englishTranslation)
        }
    }

    /// "die Gabel" → "Gabel"; leaves bare nouns untouched.
    nonisolated static func bareNoun(_ word: String) -> String {
        var trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        for article in GermanArticle.allCases {
            let prefix = article.rawValue + " "
            if trimmed.lowercased().hasPrefix(prefix) {
                trimmed = String(trimmed.dropFirst(prefix.count))
                break
            }
        }
        return trimmed.trimmingCharacters(in: .whitespaces)
    }
}

/// The fields one noun's lifetime stat keeps (`ArticleWordStat`).
protocol ArticleWordStatFacts {
    var key: String { get }
    /// Display form, no article ("Gabel").
    var noun: String { get }
    /// The correct article's raw value ("die").
    var articleRaw: String { get }
    var english: String { get }
    var timesSeen: Int { get set }
    var timesMissed: Int { get set }
    /// Consecutive rounds answered first-try; resets on a miss.
    var firstTryStreak: Int { get set }
    var lastSeenAt: Date { get set }
    var lastMissedAt: Date? { get set }
    /// Wrong articles picked for this noun, and how often.
    var wrongPicks: [String: Int] { get set }
}

extension ArticleWordStatFacts {
    var article: GermanArticle? { GermanArticle(rawValue: articleRaw) }

    /// The wrong article this noun keeps attracting (deterministic tie-break).
    var topWrongPick: GermanArticle? {
        let top = wrongPicks.max { $0.value == $1.value ? $0.key > $1.key : $0.value < $1.value }?.key
        return top.flatMap(GermanArticle.init(rawValue:))
    }

    /// Missed repeatedly and not yet re-proven — worth re-drilling.
    var isTricky: Bool {
        timesMissed >= ArticleGameService.troubleMinMisses
            && firstTryStreak < ArticleGameService.graduationStreak
    }

    /// "die Gabel" for display.
    var displayGerman: String { noun.withArticle(articleRaw) }

    /// Fold one answer of a finished round in. Returns the miss for the summary (with its
    /// lifetime count and, when it repeats, the wrong article they keep reaching for); nil for a
    /// first try.
    mutating func fold(_ outcome: ArticleAnswerOutcome, now: Date) -> ArticleRoundFeedback.RepeatMiss? {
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
        // Only a *repeating* wrong article is worth calling out by name.
        let repeated = topWrongPick.flatMap { top in
            (wrongPicks[top.rawValue] ?? 0) >= 2 ? top : nil
        }
        return .init(noun: noun, article: outcome.article, english: english,
                     timesMissed: timesMissed, repeatedWrongArticle: repeated)
    }
}

/// Rules over the der/die/das stats and rounds, shared by both apps.
enum ArticleRoundRules {
    /// The tricky nouns, most-missed (then most recently missed) first.
    static func tricky<S: ArticleWordStatFacts>(_ stats: [S]) -> [S] {
        stats
            .filter(\.isTricky)
            .sorted {
                if $0.timesMissed != $1.timesMissed { return $0.timesMissed > $1.timesMissed }
                return ($0.lastMissedAt ?? .distantPast) > ($1.lastMissedAt ?? .distantPast)
            }
    }

    /// A pure tricky-noun round, straight from the stats rows.
    static func trickyQuestions<S: ArticleWordStatFacts>(_ stats: [S]) -> [ArticleQuestion] {
        tricky(stats).compactMap { stat in
            guard let article = stat.article else { return nil }
            return ArticleQuestion(noun: stat.noun, article: article, english: stat.english)
        }
    }

    /// Personal best = the fastest *perfect* round for this source at this size. `prior` is the
    /// history before this round, already narrowed to the same topic and round size.
    static func isPersonalBest(_ result: ArticleRoundResult, prior: [some GrammarRoundTotals]) -> Bool {
        guard result.firstTryCount == result.questionCount else { return false }
        let priorBest = prior
            .filter { $0.firstTryCount == $0.questionCount && $0.questionCount > 0 }
            .map(\.durationSeconds)
            .min()
        return priorBest.map { result.durationSeconds < $0 } ?? true
    }

    /// First-try accuracy across the most recent rounds (newest first), as a whole percent.
    static func recentAccuracy(_ newestFirst: [some GrammarRoundTotals], last: Int = 10) -> Int? {
        PrepositionRoundRules.recentAccuracy(newestFirst, last: last)
    }
}

/// Android's stats and rounds read through the same rules as iOS's models.
extension ArticleWordStatRecord: ArticleWordStatFacts {}
extension ArticleRoundRecord: GrammarRoundTotals {}
