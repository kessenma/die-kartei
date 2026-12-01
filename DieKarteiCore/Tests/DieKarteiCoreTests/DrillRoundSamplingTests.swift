import Foundation
import Testing
@testable import DieKarteiCore

/// How the der/die/das game and the Kasus drill draw a round (`DrillRoundSampling`), for both apps.
@MainActor
struct DrillRoundSamplingTests {
    init() {
        // As DieKarteiCoreTests: read the app's Resources folder directly.
        let resources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("german-ai-flashcards/Resources")
        AppResources.bundle = Bundle(url: resources)!
    }

    @Test func dedupesAndNeedsAMinimum() {
        let pool = ["Tisch", "tisch", "Haus", "Blume"]
        #expect(DrillRoundSampling.sample(pool, count: 10, minimum: 4, key: { $0.lowercased() }, trickyKeys: nil) == nil)
        let round = DrillRoundSampling.sample(pool + ["Gabel"], count: 10, minimum: 4,
                                              key: { $0.lowercased() }, trickyKeys: nil)
        #expect(round.map { Set($0) } == ["Tisch", "Haus", "Blume", "Gabel"])
    }

    @Test func trickyItemsFillUpToHalf() {
        let pool = (1...20).map { "w\($0)" }
        let tricky: Set<String> = ["w1", "w2", "w3", "w4", "w5", "w6", "w7"]
        for _ in 0..<20 {
            let round = DrillRoundSampling.sample(pool, count: 10, minimum: 4, key: { $0 }, trickyKeys: tricky)!
            #expect(round.count == 10)
            #expect(Set(round).count == 10)
            #expect(round.filter { tricky.contains($0) }.count == 5)
        }
    }

    @Test func goetheRoundAndPrepositionBoard() {
        let questions = ArticleGameService.goetheQuestions(level: .a1)
        #expect(questions.count > 100)
        #expect(questions.allSatisfy { !$0.english.isEmpty })
        let session = ArticleGameService.session(topic: "Goethe A1", pool: questions, count: 15, trickyKeys: nil)
        #expect(session?.questions.count == 15)
        #expect(session?.topic == "Goethe A1")

        let pool = PrepositionService.prepositions(groups: [.akkusativ, .dativ], includeAdvanced: false)
        let drill = PrepositionService.session(topic: "Akkusativ or Dativ", pool: pool, count: 10,
                                               trickyKeys: nil, answerCases: [.dativ, .akkusativ])
        #expect(drill?.answerCases == [.akkusativ, .dativ])
        #expect(drill?.questions.allSatisfy { $0.governs == .akkusativ || $0.governs == .dativ } == true)
        #expect(PrepositionService.session(topic: "x", pool: Array(pool.prefix(3)), count: 10, trickyKeys: nil) == nil)
    }
}
