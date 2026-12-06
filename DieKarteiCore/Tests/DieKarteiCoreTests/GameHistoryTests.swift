import Foundation
import Testing
@testable import DieKarteiCore

/// The der/die/das and Card Matching history rules both apps fold a round in with
/// (`ArticleWordStatFacts`, `MatchingPairStatFacts`, `ArticleRoundRules`, `MatchingRoundRules`),
/// run on Android's records.
@MainActor
@Suite struct GameHistoryTests {
    static func t(_ seconds: Double) -> Date { Date(timeIntervalSinceReferenceDate: seconds) }

    init() {
        // As DieKarteiCoreTests: read the app's Resources folder directly (Goethe lists, prepositions).
        let resources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("german-ai-flashcards/Resources")
        AppResources.bundle = Bundle(url: resources)!
    }

    // MARK: der/die/das

    @Test func anArticleMissTwiceNamesTheWrongArticleAndTurnsTricky() {
        var stat = ArticleWordStatRecord(key: "gabel", noun: "Gabel", articleRaw: "die", english: "fork", lastSeenAt: Self.t(0))
        let miss = ArticleAnswerOutcome(noun: "Gabel", article: .die, english: "fork", firstTry: false, wrongPick: .der)

        let first = stat.fold(miss, now: Self.t(10))
        #expect(first?.timesMissed == 1)
        #expect(first?.repeatedWrongArticle == nil)
        #expect(!stat.isTricky)

        let second = stat.fold(miss, now: Self.t(20))
        #expect(second?.timesMissed == 2)
        #expect(second?.repeatedWrongArticle == .der)
        #expect(second?.displayGerman == "die Gabel")
        #expect(stat.isTricky)
        #expect(stat.wrongPicks == ["der": 2])
        #expect(stat.lastMissedAt == Self.t(20))

        // Three first-try rounds in a row graduate it.
        let hit = ArticleAnswerOutcome(noun: "Gabel", article: .die, english: "fork", firstTry: true, wrongPick: nil)
        for i in 0..<3 { #expect(stat.fold(hit, now: Self.t(30 + Double(i))) == nil) }
        #expect(!stat.isTricky)
        #expect(stat.timesSeen == 5)
    }

    @Test func trickyNounsComeMostMissedFirstAndMakeARound() {
        var a = ArticleWordStatRecord(key: "gabel", noun: "Gabel", articleRaw: "die", english: "fork")
        a.timesMissed = 2
        a.lastMissedAt = Self.t(5)
        var b = ArticleWordStatRecord(key: "tisch", noun: "Tisch", articleRaw: "der", english: "table")
        b.timesMissed = 4
        var c = ArticleWordStatRecord(key: "haus", noun: "Haus", articleRaw: "das", english: "house")
        c.timesMissed = 1
        #expect(ArticleRoundRules.tricky([a, b, c]).map(\.key) == ["tisch", "gabel"])
        #expect(ArticleRoundRules.trickyQuestions([a, b, c]).map(\.article) == [.der, .die])
    }

    @Test func articlePersonalBestIsTheFastestPerfectRound() {
        let perfect = ArticleRoundResult(outcomes: Array(repeating: .init(noun: "Tisch", article: .der, english: "table",
                                                                          firstTry: true, wrongPick: nil), count: 4),
                                         durationSeconds: 20)
        let slower = ArticleRoundRecord(topic: "Goethe A1", questionCount: 4, firstTryCount: 4, durationSeconds: 25)
        let faster = ArticleRoundRecord(topic: "Goethe A1", questionCount: 4, firstTryCount: 4, durationSeconds: 15)
        let flawed = ArticleRoundRecord(topic: "Goethe A1", questionCount: 4, firstTryCount: 3, durationSeconds: 5)
        #expect(ArticleRoundRules.isPersonalBest(perfect, prior: [slower, flawed]))
        #expect(!ArticleRoundRules.isPersonalBest(perfect, prior: [faster]))
        #expect(ArticleRoundRules.isPersonalBest(perfect, prior: [ArticleRoundRecord]()))
        #expect(ArticleRoundRules.recentAccuracy([slower, flawed]) == 88)
    }

    @Test func deckQuestionsSkipPhrasesStripBakedInArticlesAndDedupe() {
        let cards = [
            VocabCard(germanWord: "die Gabel", englishTranslation: "fork", wordType: "noun", article: "die"),
            VocabCard(germanWord: "Gabel", englishTranslation: "fork", wordType: "noun", article: "die"),
            VocabCard(germanWord: "der Meinung sein", englishTranslation: "to think", wordType: "phrase", article: nil),
            VocabCard(germanWord: "schnell", englishTranslation: "fast", wordType: "adjective", article: nil),
            VocabCard(germanWord: "Tisch", englishTranslation: "table", wordType: "noun", article: "der"),
        ]
        let questions = ArticleGameService.deckQuestions(from: cards)
        #expect(questions.map(\.noun) == ["Gabel", "Tisch"])
    }

    // MARK: Card Matching

    @Test func aPairMissedTwiceWithTheSameMeaningNamesIt() {
        var stat = MatchingPairStatRecord(key: MatchingStatsService.pairKey(german: "See", english: "lake"),
                                          german: "See", article: "der", english: "lake", lastSeenAt: Self.t(0))
        #expect(stat.key == "see|lake")
        let miss = MatchingPairOutcome(german: "See", article: "der", english: "lake", firstTry: false,
                                       wrongEnglishPicks: ["sea"])
        #expect(stat.fold(miss, now: Self.t(1))?.repeatedConfusion == nil)
        let again = stat.fold(miss, now: Self.t(2))
        #expect(again?.repeatedConfusion == "sea")
        #expect(again?.displayGerman == "der See")
        #expect(again?.timesMissed == 2)
        #expect(stat.isTricky)
        #expect(MatchingTrickyRow(stat).repeatedConfusion == "sea")

        // An anonymous miss (its English tile taken by another word) has no confusion to name.
        var other = MatchingPairStatRecord(key: "schnell|fast", german: "schnell", article: nil, english: "fast")
        let anon = MatchingPairOutcome(german: "schnell", article: nil, english: "fast", firstTry: false, wrongEnglishPicks: [])
        _ = other.fold(anon, now: Self.t(1))
        #expect(other.fold(anon, now: Self.t(2))?.repeatedConfusion == nil)
        #expect(other.displayGerman == "schnell")
    }

    @Test func matchingRulesOverRounds() {
        let perfect = MatchingRoundResult(outcomes: Array(repeating: .init(german: "See", article: "der", english: "lake",
                                                                           firstTry: true, wrongEnglishPicks: []), count: 6),
                                          durationSeconds: 30)
        let prior = [MatchingRoundRecord(topic: "A1 Vocabulary", pairCount: 6, firstTryCount: 6, durationSeconds: 40),
                     MatchingRoundRecord(topic: "A1 Vocabulary", pairCount: 6, firstTryCount: 5, durationSeconds: 10)]
        #expect(MatchingRoundRules.isPersonalBest(perfect, prior: prior))
        #expect(MatchingRoundRules.recentAccuracy(prior) == 92)
        #expect(MatchingRoundRules.recentAccuracy([MatchingRoundRecord]()) == nil)
    }

    @Test func roundsDrawUpToHalfFromTrickyPairs() {
        let cards = (0..<20).map { VocabCard(germanWord: "Wort\($0)", englishTranslation: "word \($0)") }
        let tricky = Set((0..<6).map { MatchingStatsService.pairKey(german: "Wort\($0)", english: "word \($0)") })
        let board = MatchingSession.sample(cards, maxPairs: 8, trickyKeys: tricky)
        #expect(board.count == 8)
        let drawnTricky = board.filter { tricky.contains(MatchingStatsService.pairKey(german: $0.germanWord, english: $0.englishTranslation)) }
        #expect(drawnTricky.count == 4)
        #expect(MatchingSession.sample(cards, maxPairs: 8, trickyKeys: nil).count == 8)
    }

    @Test func deckRoundsUseOnlyRealPairsAndAGoetheRoundFilesUnderItsLevel() {
        var empty = CardRecord(deck: nil, germanWord: "  ", englishTranslation: "nothing", sortOrder: 0)
        empty.wordType = "noun"
        let rows = [empty] + (1...5).map { CardRecord(deck: nil, germanWord: "Wort\($0)", englishTranslation: "word \($0)", sortOrder: $0) }
        let id = UUID()
        let session = MatchingSession.deck(MatchingSession.vocabCards(rows), topic: "Reise", deckID: id, generatorRaw: "",
                                           maxPairs: 8, trickyKeys: nil)
        #expect(session.pairCount == 5)
        #expect(session.deckID == id)
        #expect(session.subDeckLabel == "Matching · 5 pairs")
        let goethe = MatchingSession.goethe(level: .a1, deckID: nil, maxPairs: 6, trickyKeys: nil)
        #expect(goethe.topic == "A1 Vocabulary")
        #expect(goethe.generatorRaw == "goethe")
    }

    @Test func prepositionRoundsTintTheGermanColumnByCase() throws {
        let session = try #require(PrepositionService.matchingSession(topic: "Prepositions", includeAdvanced: false,
                                                                      limit: 8, colorCoded: true))
        #expect(session.pairCount == 8)
        #expect(session.cards.allSatisfy { session.germanTileTints[$0.germanWord.lowercased()] != nil })
        #expect(!session.tintLegend.isEmpty)
        let verbs = try #require(VerbPrepositionService.matchingSession(limit: 8, colorCoded: false))
        #expect(verbs.germanTileTints.isEmpty)
        #expect(verbs.topic == "Verben: Paare")
    }
}
