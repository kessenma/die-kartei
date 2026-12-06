import Foundation
import Testing
@testable import DieKarteiCore

/// The placement check (questions, scoring, the level it adopts) as both apps run it.
@MainActor
@Suite(.serialized)
struct PlacementTests {
    init() {
        let resources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("german-ai-flashcards/Resources")
        AppResources.bundle = Bundle(url: resources)!
    }

    // MARK: - A whole run

    /// Answers every question the way `pick` says, cloze included, and returns the session.
    private func run(_ pick: (PlacementItem) -> Int?) -> PlacementSession {
        let session = PlacementSession()
        var guardCount = 0
        while let item = session.current, guardCount < 100 {
            session.answer(pick(item))
            guardCount += 1
        }
        if let cloze = session.currentCloze {
            session.answerCloze(cloze.gaps.map { pick(PlacementItem(
                kind: .cloze(level: cloze.level, construct: $0.construct, gap: 0),
                prompt: cloze.title, subtitle: nil, choices: $0.choices, correctIndex: $0.correctIndex)) })
        }
        return session
    }

    @Test func aRunAsksEveryBlockAndEndsOnTheCloze() {
        let session = run { $0.correctIndex }
        #expect(session.isFinished)
        #expect(session.answers.count == session.totalItems)
        #expect(session.progress == 1)
        let kinds = session.answers.map(\.item.kind)
        #expect(kinds.filter { if case .vocab = $0 { true } else { false } }.count == PlacementService.vocabItems)
        #expect(kinds.filter { $0 == .gender }.count == PlacementService.genderItems)
        #expect(kinds.filter { $0 == .preposition }.count == PlacementService.prepositionItems)
        #expect(kinds.filter { if case .cloze = $0 { true } else { false } }.count == PlacementService.clozeGaps)
        // The two anchors open every run.
        #expect(kinds.prefix(2).allSatisfy { if case .grammar(_, _, true) = $0 { true } else { false } })
        // No question is asked twice.
        let prompts = session.answers.filter { if case .cloze = $0.item.kind { false } else { true } }.map(\.item.prompt)
        #expect(Set(prompts).count == prompts.count)
    }

    @Test func allRightReadsB2AllWrongReadsA1() {
        #expect(run { $0.correctIndex }.result().estimatedLevel == .b2)

        let wrong = run { item in (0..<item.choices.count).first { $0 != item.correctIndex } }
        #expect(wrong.result().estimatedLevel == .a1)

        let skipped = run { _ in nil }.result()
        #expect(skipped.estimatedLevel == .a1)
        #expect(skipped.itemsAnswered == 0)
        #expect(!skipped.declaredBeginner)
    }

    // MARK: - Scoring

    private typealias Count = PlacementService.LevelCount

    @Test func vocabularySetsTheBaseAndGrammarIsTheOnlyRoadToB2() {
        let b1Vocab: [GoetheLevel: Count] = [.a1: Count(correct: 2, asked: 2), .a2: Count(correct: 2, asked: 2),
                                             .b1: Count(correct: 3, asked: 4)]
        func estimate(_ grammar: [CEFRLevel: Count], cloze: Int? = nil, support: Double = 0.9) -> CEFRLevel {
            PlacementService.estimate(vocabCounts: b1Vocab, grammarCounts: grammar, article: support,
                                      preposition: support, grammarOverall: support,
                                      clozeLevel: cloze == nil ? nil : .b1, clozeCorrect: cloze)
        }
        #expect(estimate([:]) == .b1)
        #expect(estimate([.b2: Count(correct: 2, asked: 2)]) == .b2)
        // The support floor and the cloze gate each demote one level, and they stack.
        #expect(estimate([:], support: 0.3) == .a2)
        #expect(estimate([:], cloze: 1) == .a2)
        #expect(estimate([:], cloze: 1, support: 0.3) == .a1)
        #expect(estimate([:], cloze: 3) == .b1)   // the finale never promotes
    }

    @Test func grammarRescuesANarrowVocabularyMiss() {
        let vocab: [GoetheLevel: Count] = [.a1: Count(correct: 2, asked: 2), .a2: Count(correct: 2, asked: 2),
                                           .b1: Count(correct: 2, asked: 4)]   // 50 %: narrowly missed
        let held = PlacementService.estimate(
            vocabCounts: vocab, grammarCounts: [.b1: Count(correct: 2, asked: 2)],
            article: 1, preposition: 1, grammarOverall: 1, clozeLevel: nil, clozeCorrect: nil)
        let notHeld = PlacementService.estimate(
            vocabCounts: vocab, grammarCounts: [.a2: Count(correct: 2, asked: 2)],
            article: 1, preposition: 1, grammarOverall: 1, clozeLevel: nil, clozeCorrect: nil)
        #expect(held == .b1)
        #expect(notHeld == .a2)
    }

    @Test func knowledgeStripsGuessingAndShrinks() {
        // 1 in 4 right on four-choice questions is chance: nothing known.
        #expect(PlacementService.knowledge(correct: 2, asked: 8, choices: 4, blockSize: 8) == 0)
        // All right on a ten-item block is capped near 77 %.
        let full = PlacementService.knowledge(correct: 10, asked: 10, choices: 4, blockSize: 10)
        #expect(abs(full - 10.0 / 13.0) < 1e-9)
        #expect(PlacementService.knowledge(correct: 0, asked: 0, choices: 4, blockSize: 0) == 0)
    }

    @Test func glossesLoseTheirParentheses() {
        #expect(PlacementService.conciseGloss("to use, apply (to put to use for a purpose)") == "to use, apply")
        #expect(PlacementService.conciseGloss("(x)") == "(x)")
    }

    // MARK: - Storage and the level

    private final class Anchor: GermanLevelAnchor {
        var germanLevel: CEFRLevel = .a2
        var germanLevelIsDeclared = true
    }

    /// Runs `body` with the settings in a fresh suite and the attempts in a temporary folder.
    private func withScratchStores(_ body: () -> Void) {
        let suite = "placement-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let saved = (SharedDefaults.store, PlacementAttemptStore.baseDirectory)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        SharedDefaults.store = defaults
        PlacementAttemptStore.baseDirectory = folder
        PlacementAttemptStore.deleteAll()
        body()
        PlacementAttemptStore.deleteAll()
        SharedDefaults.store = saved.0
        PlacementAttemptStore.baseDirectory = saved.1
        defaults.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: folder)
    }

    @Test func adoptingAResultStoresItRecordsItAndSetsTheLevel() {
        withScratchStores {
            let session = run { $0.correctIndex }
            let anchor = Anchor()
            #expect(PlacementService.current == nil)
            #expect(!PlacementService.hasBeenOffered)

            let attempt = PlacementService.adopt(session.result(), session: session, into: anchor)

            #expect(PlacementService.current?.estimatedLevel == .b2)
            #expect(PlacementService.hasBeenOffered)
            #expect(anchor.germanLevel == .b2)
            #expect(!anchor.germanLevelIsDeclared)
            #expect(attempt?.records.count == session.answers.count)
            #expect(PlacementAttemptStore.attempts().count == 1)
            // Read back from the settings the app sees, not the package's own defaults.
            #expect(SharedDefaults.store.data(forKey: "placement.result") != nil)
        }
    }

    @Test func theBeginnerDoorRecordsADeclaredA1() {
        withScratchStores {
            let anchor = Anchor()
            let attempt = PlacementService.adopt(.beginner(), session: nil, into: anchor)
            #expect(anchor.germanLevel == .a1)
            #expect(anchor.germanLevelIsDeclared)
            #expect(attempt?.records.isEmpty == true)
            #expect(PlacementService.current?.declaredBeginner == true)
        }
    }

    @Test func declaringALevelWritesNoResult() {
        withScratchStores {
            let anchor = Anchor()
            anchor.germanLevelIsDeclared = false
            PlacementService.declare(.c1, into: anchor)
            #expect(anchor.germanLevel == .c1)
            #expect(anchor.germanLevelIsDeclared)
            #expect(PlacementService.hasBeenOffered)
            #expect(PlacementService.current == nil)
            #expect(PlacementAttemptStore.isEmpty)
        }
    }
}
