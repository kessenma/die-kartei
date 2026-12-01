import Foundation
import Testing
@testable import DieKarteiCore

/// The Lernpyramide's rules (`PyramidService`, `ConversationQualityService`, `PyramidCoachAreas`,
/// `PyramidGuide`) over Android's records. iOS runs the same code over its SwiftData models
/// (PyramidService+Platform.swift maps them).
@MainActor
@Suite struct PyramidRulesTests {
    init() {
        // The Goethe lists come from the app's Resources folder.
        let resources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("german-ai-flashcards/Resources")
        AppResources.bundle = Bundle(url: resources)!
    }

    static func summary(turns: Int, corrections: Int) -> ConversationSummary {
        ConversationSummary(strengths: [], improvements: [], patternNote: "", wordsPracticed: [],
                            correctionCount: corrections, turnCount: turns, generatedAt: Date(timeIntervalSince1970: 0))
    }

    static func snapshot(
        prepositions: [PrepositionStatRecord] = [],
        cards: [CardRecord] = [],
        stories: [StoryQuizAttemptRecord] = [],
        grammar: [String: GrammarSkill] = [:],
        logged: Int = 0,
        articles: [ArticleWordStatRecord] = [],
        matching: [MatchingPairStatRecord] = [],
        placement: PlacementResult? = nil,
        summaries: [ConversationSummary?] = []
    ) -> PyramidSnapshot {
        PyramidService.snapshot(prepositionStats: prepositions, cards: cards, storyAttempts: stories,
                                grammar: grammar, conversationsLogged: logged, articleStats: articles,
                                matchingStats: matching, placement: placement, conversationSummaries: summaries)
    }

    static func skill(_ struggle: Double) -> GrammarSkill {
        GrammarSkill(struggle: struggle, lastSeen: Date(timeIntervalSince1970: 0), samples: [])
    }

    static func card(_ word: String, interval: Int = 0, repetitions: Int = 0, lapses: Int = 0) -> CardRecord {
        var c = CardRecord(deck: nil, germanWord: word, englishTranslation: word, sortOrder: 0)
        c.interval = interval
        c.repetitions = repetitions
        c.lapses = lapses
        return c
    }

    static func story(_ id: UUID, level: String, correct: Int, of total: Int = 5) -> StoryQuizAttemptRecord {
        StoryQuizAttemptRecord(storyID: id, storyTitle: "S", levelRaw: level, questionCount: total,
                               correctCount: correct, durationSeconds: 60, wasListening: false, writtenCount: 0)
    }

    @Test func emptyPyramidHasSixUnstartedLayers() {
        let layers = PyramidService.layers(from: Self.snapshot())
        #expect(layers.map(\.id) == PyramidLayerID.allCases)
        #expect(layers.allSatisfy { !$0.hasStarted && !$0.isComplete })
        #expect(PyramidService.overallFill(layers) == 0)
        #expect(PyramidGuide.completionCaption(layers) == "Der Grundstein ist gelegt · The foundation stone is laid")
        #expect(PyramidGuide.activeLayer(layers) == .fundament)
        #expect(layers[0].detail.hasSuffix("prepositions mastered"))
    }

    @Test func matureAndRepeatedCardsAndGraduatedGamesCountAsLearned() {
        let a1 = GoetheVocabService.entries(for: .a1).map(\.word)
        var article = ArticleWordStatRecord(key: "k", noun: a1[2], articleRaw: "der", english: "x")
        article.firstTryStreak = 3
        var miss = MatchingPairStatRecord(key: "m", german: a1[3], article: nil, english: "y")
        miss.timesMissed = 1
        let cards = [Self.card(a1[0], interval: 21), Self.card(a1[1], repetitions: 3), Self.card(a1[4], interval: 5)]
        let learned = PyramidService.learnedWords(cards: cards, articleStats: [article], matchingStats: [miss])
        #expect(learned == Set([a1[0], a1[1], a1[2]].map { $0.lowercased() }))
        let s = Self.snapshot(cards: cards, articles: [article], matching: [miss])
        #expect(s.learnedA1Words == 3)
    }

    @Test func storiesPassAtEightyPercentPerDistinctStory() {
        let one = UUID(), two = UUID()
        let s = Self.snapshot(stories: [Self.story(one, level: "A1", correct: 4), Self.story(one, level: "A1", correct: 5),
                                        Self.story(two, level: "A1", correct: 3), Self.story(two, level: "A2", correct: 5)])
        #expect(s.a1StoriesPassed == 1)
        #expect(s.a2StoriesPassed == 1)
    }

    @Test func coreGrammarCountsSolidStructures() {
        let solid = Self.skill(0.1)
        let shaky = Self.skill(0.5)
        let s = Self.snapshot(grammar: ["akkusativ": solid, "dativ": shaky, "artikel": solid, "perfekt": solid])
        #expect(s.solidCoreGrammar == 2)
        let layers = PyramidService.layers(from: s)
        #expect(layers[3].earnedFill == 0.5)
        #expect(PyramidGuide.suggestion(for: .grammatikKern, PyramidGuide.Counts(grammar: ["dativ": shaky]))
                == "Next: drill \(GrammarFocus.dativ.germanLabel)")
    }

    @Test func spitzeCountsLoggedChatsUntilSummariesCanBeJudged() {
        // No summary long enough: the study log's count stands.
        var s = Self.snapshot(logged: 7, summaries: [nil, Self.summary(turns: 2, corrections: 0)])
        #expect(s.conversations == 7)
        #expect(!s.hasConversationQuality)
        #expect(PyramidService.layers(from: s)[5].detail == "7 of 20 conversations held")
        // Judged: only well-held conversations count, against the quality goal.
        s = Self.snapshot(logged: 7, summaries: [Self.summary(turns: 10, corrections: 2), Self.summary(turns: 10, corrections: 8), nil])
        #expect(s.hasConversationQuality)
        #expect(s.conversations == 1)
        #expect(s.conversationGoal == ConversationQualityService.qualityGoal)
    }

    @Test func conversationQualityDistribution() {
        let d = ConversationQualityService.distribution([Self.summary(turns: 10, corrections: 1), Self.summary(turns: 3, corrections: 0),
                                                         nil, Self.summary(turns: 4, corrections: 4)])
        #expect(d.total == 4)
        #expect(d.judged == 2)
        #expect(d.tooShort == 1)
        #expect(d.median == 0.55)
        #expect(ConversationQualityService.wellHeldCount([Self.summary(turns: 10, corrections: 1), nil]) == 1)
    }

    @Test func placementDrawsABlueprintNetOfProof() {
        let placement = PlacementResult(takenAt: Date(timeIntervalSince1970: 0), estimatedLevelRaw: "A2",
                                        vocabKnown: ["A1": 0.5], articleAccuracy: 0.9, prepositionAccuracy: 0.9,
                                        grammarAccuracy: [:], itemsAnswered: 30, declaredBeginner: false)
        let s = Self.snapshot(placement: placement)
        #expect(s.estimatedA1Words == Int((0.5 * Double(s.a1WordGoal)).rounded()))
        #expect(s.estimatedPrepositions > 0)
        let layers = PyramidService.layers(from: s)
        #expect(PyramidService.overallEarnedFill(layers) == 0)
        #expect(PyramidGuide.showsBlueprint(layers))
        #expect(layers[1].detail.hasSuffix("on the blueprint"))
        #expect(PyramidGuide.homeCaption(layers) == "0% built · blueprint from your check")
        #expect(PyramidGuide.fortschrittCaption(layers).hasSuffix("· blueprint applied"))
        #expect(PyramidGuide.placementTitle(placement) == "Placed at A2")
        // A beginner gets no blueprint.
        var beginner = placement
        beginner.declaredBeginner = true
        #expect(Self.snapshot(placement: beginner).estimatedA1Words == 0)
        #expect(PyramidGuide.placementTitle(beginner) == "Starting from zero")
        #expect(PyramidGuide.placementTitle(nil) == "Already know some German?")
    }

    @Test func coachAreasPutGrowthFirstAndRouteTheWorstFocus() {
        let rows = PyramidCoachAreas.rows(.init(
            grammar: ["dativ": Self.skill(0.6), "perfekt": Self.skill(0.05)],
            learnedWords: 12, trickyWords: 0, trickyNouns: 0, trickyPrepositions: 2, slips: 1))
        #expect(rows.map(\.id) == ["faelle", "ausrutscher", "wortschatz", "strukturen"])
        #expect(rows[0].route == .focus(.dativ))
        #expect(rows[0].verdictText == "Needs work: \(GrammarFocus.dativ.germanLabel) · 2 tricky prepositions")
        #expect(rows[1].verdictText == "Watching 1 recurring slip")
        #expect(rows[2].verdictText == "12 words proven")
        #expect(rows[3].verdictText == "Measured structures look solid")
        #expect(PyramidCoachAreas.rows(.init()).isEmpty)
        #expect(PyramidCoachAreas.area(for: .reflexivverben) == .strukturen)
        #expect(PyramidCoachAreas.area(for: .dativ) == .faelle)
    }
}
