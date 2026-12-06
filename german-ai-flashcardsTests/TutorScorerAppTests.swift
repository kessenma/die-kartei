//
//  TutorScorerAppTests.swift
//  german-ai-flashcardsTests
//
//  The tutor as a scorer in the app (docs/ON_DEVICE_AI.md ▸ 1): Passt auch with the bundled
//  dictionary, the timeout, the vetting order, the probe's bundled items. The rules themselves are
//  tested in the core (TutorScorerTests); these run on a scripted scorer, no model.
//

import Foundation
import SwiftUI
import Testing
@testable import Die_Kartei

@MainActor
@Suite struct TutorScorerAppTests {

    private func prompt() -> WriteRecallPrompt {
        WriteRecallPlanner.prompt(
            for: WriteRecallCard(german: "beginnen", english: "to begin, to start", article: nil, wordType: "verb",
                                 example: "Der Kurs soll um neun Uhr beginnen."),
            trust: .teacher)
    }

    private func result(_ typed: String) -> WrittenAnswerResult {
        WriteFaceRules.revealTyped(typed, prompt: prompt(), usedHint: false).result!
    }

    private let scorer = ScriptedTutorScorer { _, sentence in
        if sentence.contains("beginnen") { return -11.8 }
        if sentence.contains("anfangen") { return -12.3 }
        if sentence.contains("starten") { return -13.5 }
        return -25
    }

    @Test func anotherWordThatScoresAsWellFits() async throws {
        let fit = try #require(await CardDeckView.alsoFits(prompt: prompt(), result: result("anfangen"),
                                                           scorer: scorer, model: .gemma4_E2B_german))
        #expect(fit.fits && fit.isGermanWord)
        #expect(fit.word == "anfangen")
        // Both sentences went in one call, with the card's English as the user turn.
        #expect(scorer.calls.last?.candidates == ["Der Kurs soll um neun Uhr anfangen.", "Der Kurs soll um neun Uhr beginnen."])
        #expect(scorer.calls.last?.user == "Übersetze ins Deutsche: to begin, to start")
    }

    @Test func aWordFurtherBehindOrNotGermanDoesNotFit() async throws {
        let behind = try #require(await CardDeckView.alsoFits(prompt: prompt(), result: result("starten"),
                                                              scorer: scorer, model: .gemma4_E2B_german))
        #expect(!behind.fits && behind.isGermanWord)
        let made = ScriptedTutorScorer { _, _ in -11 }
        let nonsense = try #require(await CardDeckView.alsoFits(prompt: prompt(), result: result("Blorpfen"),
                                                                scorer: made, model: .gemma4_E2B_german))
        #expect(!nonsense.isGermanWord && !nonsense.fits)
    }

    @Test func aFailingOrSlowTutorGivesTodaysVerdict() async {
        let failing = ScriptedTutorScorer { _, _ in 0 }
        failing.failure = .busy
        #expect(await CardDeckView.alsoFits(prompt: prompt(), result: result("anfangen"),
                                            scorer: failing, model: .gemma4_E2B_german) == nil)
        let slow = await withTimeout(seconds: 0.1) { () async throws -> Int in
            try await Task.sleep(for: .seconds(5))
            return 1
        }
        #expect(slow == nil)
        #expect(await withTimeout(seconds: 2) { 7 } == 7)
    }

    @Test func vettingStartsAtTheCurrentCardAndWrapsAround() {
        #expect(CardDeckView.vetOrder(playOrder: [4, 2, 0, 1, 3], from: 0) == [0, 1, 3, 4, 2])
        #expect(CardDeckView.vetOrder(playOrder: [0, 1, 2], from: 9) == [0, 1, 2])
    }

    @Test func theProbeFindsTheBundledGaps() {
        let items = ScorerProbeRunner.bundledItems()
        #expect(items.count == 331)
        #expect(ScorerProbeRunner.model(named: nil) == .gemma4_E2B_german)
        #expect(ScorerProbeRunner.model(named: "granite2b") == .granite2B_german)
    }

    @Test func theScoringTutorPrefersOneInMemory() {
        let all: (MLXModel) -> Bool = { _ in true }
        #expect(TutorScorerPrefs.tutor(loaded: .granite2B_german, preferred: .gemma4_E4B_german, downloaded: all) == .granite2B_german)
        #expect(TutorScorerPrefs.tutor(loaded: .appleIntelligence, preferred: .gemma4_E4B_german, downloaded: all) == .gemma4_E4B_german)
        #expect(TutorScorerPrefs.tutor(loaded: nil, preferred: .appleIntelligence, downloaded: all) == .gemma4_E2B_german)
        #expect(TutorScorerPrefs.tutor(loaded: nil, preferred: nil, downloaded: { $0 == .granite41_3B_german }) == .granite41_3B_german)
        #expect(TutorScorerPrefs.tutor(loaded: nil, preferred: nil, downloaded: { _ in false }) == nil)
    }

    @Test func theStartScreenSwitchShowsOnlyWhenPassed() {
        // Android passes nothing; iOS passes the binding only with a tutor and something to score.
        let hidden = FlashcardPreviewOptionsView(flashcardStyle: .constant(.anki), showGermanFirst: .constant(true),
                                                 showExamplesOnGermanSide: .constant(true), autoAdvance: .constant(false),
                                                 hasExamples: false)
        #expect(hidden.scorer == nil)
        let shown = FlashcardPreviewOptionsView(flashcardStyle: .constant(.anki), showGermanFirst: .constant(true),
                                                showExamplesOnGermanSide: .constant(true), autoAdvance: .constant(false),
                                                hasExamples: false, scorer: .constant(true), scorerCaption: "Loads E2B")
        #expect(shown.scorer?.wrappedValue == true && shown.scorerCaption == "Loads E2B")
    }

    #if DEBUG
    @Test func theCannedScoresGiveTheDebugScreensTheirStates() {
        #expect(ScorerDebug.cannedScore(user: "", sentence: "Der Kurs soll um neun Uhr anfangen.")
                >= ScorerDebug.cannedScore(user: "", sentence: "Der Kurs soll um neun Uhr beginnen.") - TutorScorer.alsoFitsMargin)
        #expect(ScorerDebug.cannedScore(user: "", sentence: "Der Kurs soll um neun Uhr Tisch.")
                < ScorerDebug.cannedScore(user: "", sentence: "Der Kurs soll um neun Uhr beginnen.") - TutorScorer.alsoFitsMargin)
        let key = ScorerDebug.cannedScore(user: "", sentence: "Erfahrung mit Git")
        #expect(key - ScorerDebug.cannedScore(user: "", sentence: "Erfahrung in Git") < TutorScorer.leadThreshold)
        #expect(key - ScorerDebug.cannedScore(user: "", sentence: "Erfahrung für Git") >= TutorScorer.leadThreshold)
    }
    #endif
}
