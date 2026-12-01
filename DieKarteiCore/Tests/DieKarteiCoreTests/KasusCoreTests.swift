import Foundation
import Testing
@testable import DieKarteiCore

/// The Kasus engine as the Android app compiles it (task 5.1): the value types, the rules, the
/// path, progress and Verwechslungs-Paare, and a drill round, with the lexicon Android has (the
/// Goethe lists and the suffix rules, no Wiktionary database). Expectations are the iOS suites'
/// (KasusServiceTests, KasusConfusionTests), so a drift in the shared files shows on both sides.
@MainActor
@Suite(.serialized)
struct KasusCoreTests {
    let bank: KasusStoryBank

    init() throws {
        let resources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("german-ai-flashcards/Resources")
        AppResources.bundle = Bundle(url: resources)!
        let url = try #require(AppResources.url("kasus_stories", "json"))
        bank = try KasusStoryBank(data: Data(contentsOf: url))
    }

    private static let schluesselID = "ks-dat-a2-schluessel"

    private func schluessel() throws -> KasusPlayableStory {
        let story = try #require(bank.stories.first { $0.id == Self.schluesselID })
        return KasusService.prepare(story)
    }

    // MARK: Stories without Wiktionary

    @Test func everyBundledStoryValidatesWithAndroidsLexicon() {
        #expect(bank.stories.count >= 7)
        for story in bank.stories {
            let playable = KasusService.prepare(story)
            #expect(playable.report.passes, "\(story.id): \(playable.report.errors.map(\.code))")
            #expect(!playable.gradable.isEmpty, "\(story.id) has nothing to mark")
            #expect(!playable.sentences.isEmpty, "\(story.id) has no sentences")
        }
    }

    // MARK: Hint level and steps

    @Test func hintLevelFollowsTheLevelUntilChosen() {
        #expect(KasusHintLevel.defaultLevel(for: .a1) == .genus)
        #expect(KasusHintLevel.defaultLevel(for: .b1) == .ohne)
        #expect(KasusHintLevel.resolve(stored: "", level: .a2) == .genus)
        #expect(KasusHintLevel.resolve(stored: "viel", level: .c1) == .viel)
        #expect(KasusHintLevel.lern.harder == .viel && KasusHintLevel.ohne.harder == nil)
        #expect(KasusHintLevel.viel.neverCountsTowardSkill && !KasusHintLevel.genus.neverCountsTowardSkill)
        #expect(KasusStep.finden.roundStep == .find && KasusStep.lesen.roundStep == nil)
        #expect(KasusTipp.kasus.revealsCase && !KasusTipp.gender.revealsCase)
    }

    // MARK: Blanks and grading („Der verlorene Schlüssel“, as KasusServiceTests)

    @Test func blanksPerHintLevel() throws {
        let playable = try schluessel()
        func tally(_ blanks: [KasusBlank]) -> [GrammarCase: Int] {
            blanks.reduce(into: [:]) { $0[$1.kasus, default: 0] += 1 }
        }
        for hint in KasusHintLevel.allCases {
            #expect(tally(KasusService.blanks(in: playable, unit: .dativ, mixed: false, hint: hint)) == [.dativ: 9])
        }
        #expect(tally(KasusService.blanks(in: playable, unit: .dativ, mixed: true, hint: .ohne))
                == [.nominativ: 6, .akkusativ: 11, .dativ: 9])
        for blank in KasusService.blanks(in: playable, unit: .dativ, mixed: true, hint: .ohne) {
            #expect(blank.options.contains(blank.answer), "\(blank.target.surface)")
        }
    }

    @Test func firstPicksAreGradedAsOnIOS() throws {
        let playable = try schluessel()
        let blanks = KasusService.blanks(in: playable, unit: .dativ, mixed: true, hint: .ohne)
        func grade(_ surface: String, _ pick: String) -> KasusPickOutcome? {
            blanks.first { $0.target.surface == surface }.map { KasusService.grade(pick, for: $0) }
        }
        #expect(grade("dem Boden", "Dem") == .right)
        #expect(grade("dem Boden", "der") == .caseMiss)
        #expect(grade("der Tasche", "dem") == .genderSlip(.der))
        #expect(grade("den Schlüssel", "die") == .numberSlip)
        #expect(grade("den Schlüssel", "das") == .genderSlip(.das))
        #expect(grade("Der Schlüssel", "Den") == .caseMiss)
    }

    // MARK: Results and the coach

    private func item(_ kasus: GrammarCase, right: Bool, genus: Gender = .der) -> KasusItemResult {
        KasusItemResult(kasus: kasus, genus: genus, firstTry: right)
    }

    @Test func aResultCountsAndMovesSkillsOnlyPastTheFloor() {
        let items = [item(.dativ, right: true), item(.dativ, right: false), item(.dativ, right: true),
                     item(.akkusativ, right: true), item(.akkusativ, right: true)]
        let result = KasusRoundResult(storyID: "s", unit: .dativ, step: .fill, hintLevel: .ohne, items: items,
                                      durationSeconds: 30)
        #expect(result.askedCount == 5 && result.firstTryCount == 4 && result.answeredCount == 5)
        #expect(result.perCase[.dativ] == KasusCaseTally(asked: 3, firstTry: 2))
        // Akkusativ has two answers that count: under `minItemsPerCase`, so only Dativ moves.
        #expect(KasusService.skillMoves(for: result) == [KasusSkillMove(focus: .dativ, correct: 2, total: 3)])
        let lern = KasusRoundResult(storyID: "s", unit: .dativ, step: .fill, hintLevel: .lern, items: items,
                                    durationSeconds: 30)
        #expect(KasusService.skillMoves(for: lern).isEmpty, "Lernhilfe never counts")
        // 4 of 5 is the 80% threshold, but Ohne Hilfe has no harder level; Genus-Hilfe does.
        #expect(!KasusService.offersHarder(result))
        let genus = KasusRoundResult(storyID: "s", unit: .dativ, step: .fill, hintLevel: .genus, items: items,
                                     durationSeconds: 30)
        #expect(KasusService.offersHarder(genus))
    }

    // MARK: Progress and the path (KasusServiceTests.kasusPath, on plain rounds)

    struct Round: KasusRoundFacts {
        var date = Date().addingTimeInterval(-86_400)
        var storyID: String
        var unitRaw: String
        var stepRaw: String
        var hintLevelRaw = ""
        var askedCount = 1
        var firstTryCount = 1
        var wrongCount = 0
        var durationSeconds = 0
        var feedbackModeRaw = ""
        var markCaseRaw = ""
        var countsAsStudy = true
        var items: [KasusRoundItem] = []
        var perCase: [GrammarCase: KasusCaseTally] = [:]
        var revealedAnswers = false
    }

    @Test func theHubsWeiterRowOverSyntheticHistory() throws {
        let story = try #require(bank.stories.first { $0.id == Self.schluesselID })
        let only = bank.only([story.id])
        func played(_ steps: [(String, KasusUnit, KasusRoundStep)]) -> [Round] {
            steps.map { Round(storyID: $0.0, unitRaw: $0.1.rawValue, stepRaw: $0.2.rawValue) }
        }
        func next(_ level: CEFRLevel, _ rounds: [Round], shaky: [GrammarFocus] = []) -> String {
            let hero = KasusPath.next(shaky: shaky, level: level, rounds: rounds, bank: only)
            return "\(hero.unit.rawValue) · \(hero.subtitle)"
        }
        let title = "„\(story.title)“"
        let findOnly = played([(story.id, .dativ, .find)])
        let storyDone = played([(story.id, .dativ, .find), (story.id, .dativ, .fill)])
        let everything = storyDone + played(KasusUnit.allCases.map { (KasusService.quickRoundID(for: $0), $0, .quick) })

        #expect(next(.a1, []) == "dativ · \(title) · Lesen")
        #expect(next(.b1, findOnly) == "dativ · \(title) · Endungen")
        #expect(next(.a2, findOnly) == "akkusativ · Schnellrunde · Nom + Akk")
        #expect(next(.b1, storyDone) == "dativ · Schnellrunde · Nom + Akk + Dat")
        #expect(next(.b1, everything) == "dativ · Wiederholen · \(title)")
        #expect(next(.b1, everything, shaky: [.dativ]) == "dativ · \(title) · Endungen")

        let a1 = KasusPath.next(shaky: [], level: .a1, rounds: [], bank: bank)
        #expect(a1.unit == .nominativ && a1.step == .lesen && a1.reason == .newStory)
        #expect(a1.storyID == bank.stories(for: .nominativ).first?.id)

        let progress = KasusProgress(rounds: storyDone)
        #expect(progress.isFinished(story) && !progress.quickRoundDone(.dativ))
    }

    @Test func roundFactsReadTheRawValuesAsTheModelDoes() {
        let marking = Round(storyID: "s", unitRaw: "dativ", stepRaw: "find", askedCount: 10, firstTryCount: 6,
                            wrongCount: 2, feedbackModeRaw: "amEnde", markCaseRaw: "dativ")
        #expect(marking.unit == .dativ && marking.topic == .kasus(.dativ) && marking.step == .find)
        #expect(marking.isMarkingRound && !marking.isLegacyStoryRound && marking.isListed)
        #expect(marking.markScore == KasusMarkScore(caseWords: 10, right: 6, wrong: 2))
        #expect(marking.stepLabel == "Markieren · Dativ")
        let legacy = Round(storyID: "s", unitRaw: "dativ", stepRaw: "fill")
        #expect(legacy.isLegacyStoryRound && legacy.markScore == nil)
        let lesson = Round(storyID: "concept-dativ-lesson", unitRaw: "dativ", stepRaw: "lesson")
        #expect(lesson.isLessonRound && !lesson.isListed)
        #expect(KasusProgress(rounds: [lesson]).lessonRead(.dativ))
    }

    // MARK: Verwechslungs-Paare (KasusConfusionTests.biasedPair)

    @Test func aBiasedLearnersPairComesOutOnTop() {
        func item(answer: String, pick: String, kasus: GrammarCase = .dativ) -> KasusRoundItem {
            KasusRoundItem(sentence: "Ich helfe \(answer) Mann.", phraseStart: 10, phrase: "\(answer) Mann", answer: answer,
                           pick: pick, kasus: kasus, genus: .der,
                           outcome: pick == answer ? .right : .caseMiss, explanation: "why")
        }
        let rounds = [
            Round(storyID: "quick-dativ", unitRaw: "dativ", stepRaw: "quick",
                  items: [item(answer: "dem", pick: "den"), item(answer: "dem", pick: "den"),
                          item(answer: "den", pick: "dem", kasus: .akkusativ), item(answer: "dem", pick: "dem"),
                          item(answer: "der", pick: "die", kasus: .nominativ)]),
            Round(storyID: Self.schluesselID, unitRaw: "dativ", stepRaw: "fill",
                  items: [item(answer: "dem", pick: "den"), item(answer: "dem", pick: "den"),
                          item(answer: "dem", pick: "den"), item(answer: "dem", pick: "der")]),
        ]
        let pairs = KasusConfusion.pairs(rounds: rounds)
        #expect(pairs.first == KasusConfusionPair(a: "den", b: "dem", count: 6, genus: .der))
        #expect(pairs.map(\.count) == [6, 1, 1])
        #expect(KasusConfusion.standout(rounds: rounds)?.label == "dem ↔ den")
        let session = KasusConfusion.drill(for: pairs[0])
        #expect(session?.kind == .pair)
    }

    // MARK: A drill round

    /// A one-tap module over three fixed questions: right when the pick is the item's case.
    struct CaseQuiz: KasusDrillGrading {
        struct Item: Identifiable { let id: Int; let kasus: GrammarCase }
        var kind: KasusDrillKind { .quick }

        func compose(_ session: GrammarDrillSession, rng: inout KasusSeededRandom) -> [Item]? {
            [Item(id: 0, kasus: .akkusativ), Item(id: 1, kasus: .dativ), Item(id: 2, kasus: .dativ)]
        }

        func answer(_ pick: GrammarCase, for item: Item, step: Int, partial: inout Never?) -> KasusDrillOutcome<Never> {
            let result = KasusItemResult(kasus: item.kasus, genus: .der, firstTry: pick == item.kasus)
            return .graded(KasusGradedAnswer(outcome: pick == item.kasus ? .right : .caseMiss, kasus: item.kasus,
                                             explanation: "", result: result))
        }

        func debugPick(for item: Item, partial: Never?, want: KasusDebugWant) -> GrammarCase? {
            want == .right ? item.kasus : .nominativ
        }
    }

    @Test func aDrillRoundGradesAndBecomesAResult() throws {
        let module = CaseQuiz()
        let session = GrammarDrillSession(kind: .quick, topic: .kasus(.dativ))
        var rng = KasusSeededRandom(seed: 7)
        var round = KasusDrillRound<CaseQuiz>(items: try #require(module.compose(session, rng: &rng)))
        _ = round.answer(.akkusativ, with: module)
        _ = round.answer(.akkusativ, with: module)
        round.markLastScaffolded()
        _ = round.answer(.dativ, with: module)
        #expect(round.isFinished && round.firstTryCount == 2)
        if case .ignored = round.answer(.dativ, with: module) {} else { Issue.record("a finished round takes no pick") }
        let result = round.result(module: module, session: session, durationSeconds: 12)
        #expect(result.step == .quick && result.topic == .kasus(.dativ) && result.id == round.id)
        #expect(result.storyID == KasusService.quickRoundID(for: .dativ))
        #expect(result.items.map(\.scaffolded) == [false, true, false])
        #expect(module.meta == KasusDrillKind.quick.meta && !module.defersFeedback)
    }

    @Test func seededRandomnessRepeats() {
        var a = KasusSeededRandom(seed: 42), b = KasusSeededRandom(seed: 42)
        let first = (0..<5).map { _ in a.next() }
        #expect(first == (0..<5).map { _ in b.next() })
    }

    // MARK: Topics and areas

    @Test func everyTopicHasExercisesAndAReference() {
        for topic in GrammarTopic.allCases {
            #expect(!topic.exercises().isEmpty, "\(topic.key)")
            #expect(GrammarTopic(key: topic.key) == topic)
        }
        #expect(GrammarTopic.reflexiv.reference == .reflexivePronouns)
        #expect(!GrammarArea.allCases.isEmpty)
    }

    // MARK: Fortschritt

    struct Totals: GrammarRoundTotals {
        var date: Date
        var questionCount: Int
        var firstTryCount: Int
        var durationSeconds: Int
    }

    @Test func progressTotalsKeepTheCasePathsBars() {
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        let kasus = [Round(date: day, storyID: "s", unitRaw: "dativ", stepRaw: "fill", askedCount: 4, firstTryCount: 3,
                           durationSeconds: 60, perCase: [.dativ: KasusCaseTally(asked: 4, firstTry: 3)]),
                     Round(date: day, storyID: "r", unitRaw: GrammarTopic.reflexivKey, stepRaw: "quick", askedCount: 5,
                           firstTryCount: 5, durationSeconds: 30, perCase: [.akkusativ: KasusCaseTally(asked: 5, firstTry: 5)])]
        let progress = GrammarProgress(kasus: kasus,
                                       articles: [Totals(date: day, questionCount: 10, firstTryCount: 8, durationSeconds: 90)],
                                       prepositions: [])
        #expect(progress.rounds == 3 && progress.answers == 19 && progress.totalSeconds == 180)
        #expect(progress.perCase == [.dativ: KasusCaseTally(asked: 4, firstTry: 3)], "reflexive rounds bank no bars")
        #expect(progress.activeDays == 1)
    }
}
