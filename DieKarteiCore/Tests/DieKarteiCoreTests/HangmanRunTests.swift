import Foundation
import Testing
@testable import DieKarteiCore

/// Galgenmännchen's round bookkeeping (`HangmanRun`) and the shared source rules (`GameSources`)
/// both apps play with.
@MainActor
@Suite struct HangmanRunTests {
    init() {
        // As DieKarteiCoreTests: read the app's Resources folder directly (Goethe lists).
        let resources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("german-ai-flashcards/Resources")
        AppResources.bundle = Bundle(url: resources)!
    }

    static func words(_ count: Int) -> [GameWord] {
        let pool = ["Blume", "Tisch", "Fenster", "Mädchen", "Straße", "Brot", "Wasser", "Stuhl",
                    "Lampe", "Garten", "Schule", "Auto", "Hund", "Katze", "Vogel", "Baum",
                    "Wolke", "Sonne", "Regen", "Abend", "Morgen", "Nacht"]
        return pool.prefix(count).compactMap { GameWord(german: $0, english: "x") }
    }

    static func win(_ run: inout HangmanRun) {
        for letter in Set(run.state.letters) { run.state.guess(letter) }
    }

    static func lose(_ run: inout HangmanRun) {
        let letters = Set(run.state.letters)
        for key in GameLetters.hangmanKeys where !letters.contains(key) && !run.state.isOver {
            run.state.guess(key)
        }
    }

    /// The docs capture's round: 20 words, 14 solved (the last one too), 6 lost. The summary
    /// read „13/19 gelöst“ because it missed the last word; every word counts now.
    @Test func aTwentyWordRoundCountsEveryWordIncludingTheLast() {
        let lostAt: Set<Int> = [2, 5, 8, 11, 14, 17]
        var run = HangmanRun(words: Self.words(20))
        var finished = false
        for i in 0..<20 {
            #expect(run.number == i + 1)
            #expect(run.isLastWord == (i == 19))
            if lostAt.contains(i) { Self.lose(&run) } else { Self.win(&run) }
            finished = run.advance()
            #expect(finished == (i == 19))
        }
        #expect(run.isFinished)
        #expect(run.outcomes.count == 20)
        #expect(run.outcomes.last?.word.german == "Abend")
        #expect(run.outcomes.last?.solved == true)
        #expect(run.summary.solvedLine == "14/20")
        #expect(run.summary.clean == 14)

        let session = HangmanSession(words: Self.words(20), topic: "Goethe A1")
        let result = run.result(session: session, durationSeconds: 90)
        #expect(result.attempted == 20)
        #expect(result.solved == 14)
        #expect(result.missedWords.count == 6)
    }

    /// The debug round (eight words, all lost) read „0/7“.
    @Test func anEightWordRoundOfLossesIsZeroOfEight() {
        var run = HangmanRun(words: Self.words(8), openingGuesses: ["X", "Y", "Q", "J", "V"])
        #expect(run.state.missCount == 5)
        while !run.isFinished {
            Self.lose(&run)
            run.advance()
        }
        #expect(run.summary.solvedLine == "0/8")
    }

    @Test func aWordStillInPlayIsNotBankedAndAFinishedRoundBanksNothingMore() {
        var run = HangmanRun(words: Self.words(2))
        #expect(run.advance() == false)
        #expect(run.outcomes.isEmpty)
        #expect(run.number == 1)

        Self.win(&run)
        #expect(run.advance() == false)
        Self.lose(&run)
        #expect(run.advance() == true)
        #expect(run.advance() == true)
        #expect(run.outcomes.count == 2)
        #expect(run.summary.solvedLine == "1/2")
        // A miss makes a solved word not clean.
        #expect(run.outcomes[0].clean)
    }

    @Test func endingEarlyRecordsOnlyTheFinishedWords() {
        var run = HangmanRun(words: Self.words(10))
        Self.win(&run); run.advance()
        Self.lose(&run); run.advance()
        run.state.guess("E")   // the third word, left mid-guess
        let result = run.result(session: HangmanSession(words: Self.words(10), topic: "t"),
                                durationSeconds: 30)
        #expect(result.attempted == 2)
        #expect(result.solved == 1)
    }

    // MARK: - Sources

    @Test func goetheRowsAndARoundFromThem() {
        let requirements = SpielKind.hangman.requirements
        let rows = GameSources.goetheRows(requirements: requirements)
        #expect(rows.count == GoetheLevel.allCases.count)
        #expect(rows.allSatisfy { $0.isEnough })
        #expect(rows.first?.title == "Goethe A1")

        let pool = GameWordPool(words: GameSources.goetheCandidates(.a1), label: "Goethe A1",
                                source: .goethe(.a1), deckID: nil, generatorRaw: "goethe")
        let words = GameSources.roundWords(pool, kind: .hangman, seed: 7)
        #expect(words != nil)
        #expect(requirements.wordCount.contains(words?.count ?? 0))
        #expect(GameSources.roundWords(pool, kind: .hangman, seed: 7)?.map(\.german)
                == words?.map(\.german))
    }

    @Test func aThinDeckIsToppedUpAndNamedSo() {
        let requirements = SpielKind.hangman.requirements
        let deckID = UUID()
        let thin = Self.words(3)
        let row = GameSources.row(source: .deck(deckID), title: "Küche", words: thin,
                                  requirements: requirements, deckID: deckID)
        #expect(row?.isEnough == false)
        #expect(row?.subtitle.hasPrefix("3 Wörter") == true)
        #expect(GameSources.row(source: .deck(deckID), title: "Leer", words: [],
                                requirements: requirements) == nil)

        let base = GameWordPool(words: thin, label: "Küche", source: .deck(deckID), deckID: deckID)
        let goethe = GameSources.toppedUp(base, from: .a1, needed: 5, requirements: requirements)
        #expect(goethe.words.count == 8)
        #expect(goethe.toppedUp == .goethe(.a1))
        #expect(goethe.deckID == deckID)

        let other = GameTopUpDeck(id: UUID(), topic: "Garten",
                                  words: Self.words(10))   // shares the first three words
        let both = GameSources.toppedUp(base, with: other)
        #expect(both.words.count == 10)
        #expect(both.deckID == nil)
        #expect(both.label == "Küche + Garten")
        #expect(both.toppedUp == .moreDecks)
    }

    @Test func aCardRecordKeepsItsPictureForTheClue() {
        let deck = UUID()
        var card = CardRecord(id: UUID(), deck: deck, germanWord: "Apfel", englishTranslation: "apple")
        card.article = "der"
        card.imageFileName = "apfel.jpg"
        let word = GameWord(card, deckID: deck)
        #expect(word?.display == "der Apfel")
        let clue = HangmanClue.resolve(for: word!, mode: .pictureFirst) { _ in false }
        // No file on the device: the English, as iOS shows for a missing picture.
        #expect(clue == .english("apple"))
        #expect(HangmanClue.resolve(for: word!, mode: .pictureFirst) { _ in true }
                == .picture(fileName: "apfel.jpg", deckID: deck))
    }
}
