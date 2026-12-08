//
//  VocabGameRecordTests.swift
//  german-ai-flashcardsTests
//
//  Popper and Runner on iOS (docs/SPRECHSPIELE.md ▸ A): a deck's pictures reach the game words and
//  the setup rows, and a finished round lands in the Spiele bucket, never as flashcard reviews.
//  The engines and the matcher are tested in DieKarteiCore (VocabGameTests).
//

import Foundation
import SwiftData
import Testing
@testable import Die_Kartei

@MainActor
@Suite("Popper und Runner")
struct VocabGameRecordTests {

    static func deck(pictured: Int, plain: Int) -> SavedDeck {
        let names = ["Apfel", "Hund", "Katze", "Haus", "Blume", "Banane", "Stuhl", "Fenster", "Tisch"]
        let cards = names.prefix(pictured + plain).enumerated().map { index, name in
            let card = SavedCard(germanWord: name, englishTranslation: name.lowercased(), wordType: "noun",
                                 article: "der", exampleSentence: "", sortOrder: index)
            if index < pictured { card.imageFileName = "\(name).png" }
            return card
        }
        return SavedDeck(topic: "Bilder", wordCount: cards.count, includeExamples: false, cards: cards)
    }

    @Test func deckPicturesReachTheRowAndTheRound() {
        let deck = Self.deck(pictured: 3, plain: 3)
        let words = deck.gameWords
        #expect(words.count { $0.imageDeckID == deck.id && $0.imageFileName != nil } == 3)

        let requirements = VocabGameRules.requirements(mode: .speak, picturesOnly: false)
        let row = GameSources.row(source: .deck(deck.id), title: deck.topic, words: words,
                                  requirements: requirements)
        #expect(row?.subtitle == "6 Wörter · 3 mit Bild")
        #expect(row?.isEnough == true)

        // Pictures only: three pictured words are enough to speak, not to tap.
        let speakOnly = GameSources.row(source: .deck(deck.id), title: deck.topic, words: words,
                                        requirements: VocabGameRules.requirements(mode: .speak, picturesOnly: true))
        #expect(speakOnly?.isEnough == true)
        let tapOnly = GameSources.row(source: .deck(deck.id), title: deck.topic, words: words,
                                      requirements: VocabGameRules.requirements(mode: .tap, picturesOnly: true))
        #expect(tapOnly?.isEnough == false)

        let pool = GameWordPool(words: words, label: deck.topic, source: .deck(deck.id), deckID: nil)
        let round = GameSources.roundWords(pool, kind: .popper, requirements: requirements, seed: 3)
        #expect(round?.prefix(3).allSatisfy { $0.imageFileName != nil } == true)
    }

    @Test func letterGamesIgnorePictures() {
        let words = Self.deck(pictured: 2, plain: 6).gameWords
        let fit = GameWordFitter.fit(words, to: SpielKind.hangman.requirements)
        #expect(!GameSources.subtitle(for: fit, requirements: SpielKind.hangman.requirements).contains("Bild"))
    }

    @Test func aRoundLandsInTheGamesBucketNotInCards() async {
        let context = ModelContext(ModelContainer.inMemory([StudyDay.self, LearnerProfile.self, ArchivedMemoryItem.self]))
        let words = Self.deck(pictured: 0, plain: 6).gameWords
        let session = VocabGameSession(kind: .runner, words: words, topic: "Bilder",
                                       options: VocabGameOptions(mode: .speak), seed: 5)
        var result: SpieleRoundResult?
        let model = VocabGamePlayModel(session: session, ear: CannedVocabGameEar(.auto(every: 1.2)),
                                       voice: nil) { result = $0 }
        await model.prepare(countdown: 0)
        model.fastForward(61)
        let round = try! #require(result)
        #expect(round.kind == .runner)
        #expect(round.solved > 0)
        #expect(round.durationSeconds == 60)
        #expect(round.cleanWins.isEmpty)

        SpieleScoringService.record(round, in: context)
        let days = try! context.fetch(FetchDescriptor<StudyDay>())
        #expect(days.count == 1)
        #expect(days.first?.gameWordsSolved == round.solved)
        #expect(days.first?.gameSeconds == 60)
        #expect(days.first?.cardsReviewed == 0)
    }
}
