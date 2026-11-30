//
//  GameHistoryTests.swift
//  german-ai-flashcardsTests
//
//  der/die/das and Card Matching history: iOS's SwiftData `recordRound`s fold a round in by the
//  rules shared with the Android app (`ArticleWordStatFacts`, `MatchingPairStatFacts`), so the same
//  rounds played into Android's records give the same rows and the same summary.
//

import Foundation
import SwiftData
import Testing
@testable import Die_Kartei

@MainActor
@Suite struct GameHistoryTests {
    private func store() throws -> (container: ModelContainer, context: ModelContext) {
        let container = try ModelContainer(
            for: SavedDeck.self, SavedCard.self, QuizResult.self, StudyDay.self, LearnerProfile.self,
            ArchivedMemoryItem.self, ArticleWordStat.self, ArticleRound.self, MatchingPairStat.self, MatchingRound.self,
            configurations: SwiftData.ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        return (container, ModelContext(container))
    }

    private func articleRound(_ picks: [(String, GermanArticle, GermanArticle?)], seconds: Int) -> ArticleRoundResult {
        ArticleRoundResult(outcomes: picks.map { noun, article, wrong in
            ArticleAnswerOutcome(noun: noun, article: article, english: noun.lowercased(), firstTry: wrong == nil, wrongPick: wrong)
        }, durationSeconds: seconds)
    }

    @Test func articleRoundsFoldAsAndroidFoldsThem() throws {
        let (container, context) = try store()
        _ = container
        let rounds = [
            articleRound([("Gabel", .die, .der), ("Tisch", .der, nil), ("Haus", .das, nil), ("Blume", .die, nil)], seconds: 30),
            articleRound([("Gabel", .die, .der), ("Tisch", .der, nil), ("Haus", .das, .die), ("Blume", .die, nil)], seconds: 25),
            articleRound([("Gabel", .die, nil), ("Tisch", .der, nil), ("Haus", .das, nil), ("Blume", .die, nil)], seconds: 20),
        ]
        var records: [String: ArticleWordStatRecord] = [:]
        for (i, round) in rounds.enumerated() {
            let feedback = ArticleGameService.recordRound(round, topic: "Goethe A1", feedCoach: false, in: context)
            let now = Date()
            var androidMisses: [ArticleRoundFeedback.RepeatMiss] = []
            for outcome in round.outcomes {
                let key = ArticleGameService.key(for: outcome.noun)
                var stat = records[key] ?? ArticleWordStatRecord(key: key, noun: outcome.noun,
                                                                 articleRaw: outcome.article.rawValue, english: outcome.english)
                if let miss = stat.fold(outcome, now: now) { androidMisses.append(miss) }
                records[key] = stat
            }
            androidMisses.sort { $0.timesMissed > $1.timesMissed }
            #expect(feedback.misses.map(\.noun) == androidMisses.map(\.noun), "round \(i)")
            #expect(feedback.misses.map(\.timesMissed) == androidMisses.map(\.timesMissed), "round \(i)")
            #expect(feedback.misses.map(\.repeatedWrongArticle) == androidMisses.map(\.repeatedWrongArticle), "round \(i)")
            // The third round is the first perfect one at this size: a personal best.
            #expect(feedback.isPersonalBest == (i == 2), "round \(i)")
        }
        let stats = try context.fetch(FetchDescriptor<ArticleWordStat>())
        for stat in stats {
            let record = try #require(records[stat.key])
            #expect((stat.timesSeen, stat.timesMissed, stat.firstTryStreak) ==
                    (record.timesSeen, record.timesMissed, record.firstTryStreak), "\(stat.key)")
            #expect(stat.wrongPicks == record.wrongPicks, "\(stat.key)")
            #expect(stat.isTricky == record.isTricky, "\(stat.key)")
        }
        #expect(ArticleGameService.trickyWords(in: context).map(\.key) == ["gabel"])
        #expect(ArticleGameService.trickyQuestions(in: context).map(\.noun) == ["Gabel"])
    }

    @Test func matchingRoundsFoldAsAndroidFoldsThem() throws {
        let (container, context) = try store()
        _ = container
        func outcome(_ german: String, _ english: String, _ wrong: [String]) -> MatchingPairOutcome {
            MatchingPairOutcome(german: german, article: german == "See" ? "der" : nil, english: english,
                                firstTry: wrong.isEmpty, wrongEnglishPicks: wrong)
        }
        let rounds = [
            MatchingRoundResult(outcomes: [outcome("See", "lake", ["sea"]), outcome("schnell", "fast", [])], durationSeconds: 12),
            MatchingRoundResult(outcomes: [outcome("See", "lake", ["sea"]), outcome("schnell", "fast", [])], durationSeconds: 11),
        ]
        var records: [String: MatchingPairStatRecord] = [:]
        for round in rounds {
            let feedback = MatchingStatsService.recordRound(round, topic: "A1 Vocabulary", feedCoach: false, in: context)
            var androidMisses: [MatchingRoundFeedback.RepeatMiss] = []
            for o in round.outcomes {
                let key = MatchingStatsService.pairKey(german: o.german, english: o.english)
                var stat = records[key] ?? MatchingPairStatRecord(key: key, german: o.german, article: o.article, english: o.english)
                if let miss = stat.fold(o, now: Date()) { androidMisses.append(miss) }
                records[key] = stat
            }
            #expect(feedback.misses.map(\.id) == androidMisses.map(\.id))
            #expect(feedback.misses.map(\.repeatedConfusion) == androidMisses.map(\.repeatedConfusion))
        }
        let see = try #require(try context.fetch(FetchDescriptor<MatchingPairStat>()).first { $0.key == "see|lake" })
        #expect(see.isTricky)
        #expect(see.confusions == ["sea": 2])
        #expect(see.displayGerman == "der See")
        #expect(MatchingTrickyRow(see).repeatedConfusion == "sea")
        #expect(MatchingStatsService.trickyPairKeys(in: context) == ["see|lake"])
    }
}
