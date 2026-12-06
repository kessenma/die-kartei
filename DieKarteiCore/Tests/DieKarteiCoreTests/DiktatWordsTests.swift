import Foundation
import Testing
@testable import DieKarteiCore

/// Diktat ▸ Wörter (`DiktatWordSource`), the bold target (`DiktatHighlight`) and the second try
/// (`HoerenItem.corrected`). docs/HOEREN.md ▸ Diktat ▸ Wörter aus einem Deck.
@MainActor
@Suite struct DiktatWordsTests {
    static let now = Date(timeIntervalSinceReferenceDate: 817_000_000)

    @Test func spokenTextIsTheCardsGermanWithItsArticle() {
        #expect(DiktatWordSource.spoken(germanWord: "Bahnhof", article: "der", wordType: "noun") == "der Bahnhof")
        #expect(DiktatWordSource.spoken(germanWord: "der Bahnhof", article: "der", wordType: "noun") == "der Bahnhof")
        #expect(DiktatWordSource.spoken(germanWord: "abfahren", article: nil, wordType: "verb") == "abfahren")
        // Sheet notation is not part of the word.
        #expect(DiktatWordSource.spoken(germanWord: "Tisch, -e", article: "der", wordType: "noun") == "der Tisch")
        #expect(DiktatWordSource.spoken(germanWord: "binden / band / hat gebunden", article: nil, wordType: nil) == "binden")
    }

    @Test func aPhraseIsReadWholeAndNeverGetsAnArticle() {
        #expect(DiktatWordSource.spoken(germanWord: "Meinung sein", article: "der", wordType: CardKind.phrase) == "Meinung sein")
        #expect(DiktatWordSource.spoken(germanWord: "eine Störung beheben", article: nil, wordType: CardKind.phrase) == "eine Störung beheben")
    }

    @Test func cardsADictationCantAskAreLeftOut() {
        #expect(DiktatWordSource.spoken(germanWord: "jdm. helfen", article: nil, wordType: CardKind.phrase) == nil)
        #expect(DiktatWordSource.spoken(germanWord: "sich (an etw.) erinnern", article: nil, wordType: nil) == nil)
        #expect(DiktatWordSource.spoken(germanWord: "Bub / Junge", article: "der", wordType: "noun") == nil)
        #expect(DiktatWordSource.spoken(germanWord: "um 8 Uhr", article: nil, wordType: CardKind.phrase) == nil)
        #expect(DiktatWordSource.spoken(germanWord: "", article: nil, wordType: nil) == nil)
    }

    static func card(_ german: String, article: String? = nil, due: Double? = nil, reviews: Int = 0,
                     lapses: Int = 0, lastRight: Bool? = nil) -> DiktatWordCandidate {
        DiktatWordCandidate(germanWord: german, article: article, wordType: article == nil ? nil : "noun",
                            english: german + " (en)", nextReviewDate: due.map { now.addingTimeInterval($0) },
                            totalReviews: reviews, lapses: lapses, lastReviewWasCorrect: lastRight)
    }

    @Test func tiersPutDueAndWeakFirst() {
        let dueWeak = Self.card("Haus", article: "das", due: -10, reviews: 3, lapses: 1)
        let due = Self.card("Hund", article: "der", due: -10, reviews: 3, lastRight: true)
        let weak = Self.card("Katze", article: "die", due: 86_400, reviews: 2, lastRight: false)
        let new = Self.card("Maus", article: "die")
        let known = Self.card("Baum", article: "der", due: 86_400 * 9, reviews: 5, lastRight: true)
        #expect([dueWeak, due, weak, new, known].map { DiktatWordSource.tier($0, now: Self.now) } == [0, 1, 2, 3, 4])
    }

    @Test func aRoundTakesTheLowestTiersAndEachWordOnce() {
        let cards = [
            Self.card("Baum", article: "der", due: 86_400 * 9, reviews: 5, lastRight: true),
            Self.card("Haus", article: "das", due: -10, reviews: 3, lapses: 1),
            Self.card("Haus", article: "das", due: -10, reviews: 3, lapses: 1),
            Self.card("Maus", article: "die"),
            Self.card("Hund", article: "der", due: -10, reviews: 3, lastRight: true),
            Self.card("jdm. helfen"),
        ]
        var rng = SeededGenerator(seed: 7)
        let round = DiktatWordSource.pick(cards, count: 3, level: .a1, now: Self.now, rng: &rng)
        #expect(Set(round.map(\.text)) == ["das Haus", "der Hund", "die Maus"])
        #expect(round.allSatisfy { $0.source == .deck && $0.headword == $0.text })
        var rng2 = SeededGenerator(seed: 7)
        #expect(DiktatWordSource.pick(cards, count: 10, level: .a1, now: Self.now, rng: &rng2).count == 4)
    }

    @Test func theChoiceCountsUsableAndDueOrWeakCards() {
        let id = UUID()
        let choice = DiktatWordSource.choice(id: id, name: "Deck", cards: [
            Self.card("Haus", article: "das", due: -10, reviews: 3, lapses: 1),
            Self.card("Maus", article: "die"),
            Self.card("jdm. helfen"),
        ], now: Self.now)
        #expect(choice.wordCount == 2 && choice.dueOrWeakCount == 1)
        #expect(DiktatWordSource.isDeckRound(DiktatWordSource.sourceRaw(deck: id)))
        #expect(!DiktatWordSource.isDeckRound("vocab,perfekt"))
    }

    @Test func aWordRoundCountsTheFirstCapital() {
        let lower = DiktatScorer.score(reference: "Haus", typed: "haus", firstWordCaseFree: false)
        #expect(lower.tokens.first?.cls == .capital)
        // Still counted as heard, as in a sentence.
        #expect(lower.isPerfect)
        #expect(DiktatScorer.score(reference: "Haus", typed: "haus").tokens.first?.cls == .right)
        let article = DiktatScorer.score(reference: "der Tisch", typed: "den Tisch", firstWordCaseFree: false)
        #expect(article.tokens.first?.cls == .ending && !article.isPerfect)
        let umlaut = DiktatScorer.score(reference: "die Straße", typed: "die Strasse", firstWordCaseFree: false)
        #expect(umlaut.tokens.last?.cls == .umlautEszett)
    }

    @Test func theTargetIsSetInBold() {
        let result = DiktatScorer.score(reference: "Ich warte am Bahnhof auf meinen Bruder.",
                                        typed: "Ich warte am Bahnhof auf meinem Bruder")
        let ids = DiktatHighlight.tokenIDs(target: DiktatHighlight.target(fromHeadword: "der Bahnhof"), in: result)
        #expect(ids.compactMap { id in result.tokens.first { $0.id == id }?.reference } == ["Bahnhof"])
        // A stem with an ending (Bahnhofs), not the article elsewhere in the sentence.
        let genitive = DiktatScorer.score(reference: "Der Platz des Bahnhofs ist groß.", typed: "")
        let g = DiktatHighlight.tokenIDs(target: "Bahnhof", in: genitive)
        #expect(g.compactMap { id in genitive.tokens.first { $0.id == id }?.reference } == ["Bahnhofs"])
        #expect(DiktatHighlight.target(fromHeadword: "abfahren") == "abfahren")
        #expect(DiktatHighlight.tokenIDs(target: nil, in: result).isEmpty)
    }

    @Test func theSecondTryIsKeptApartFromTheScore() throws {
        var item = HoerenItem(id: 0, expected: "die Straße", spoken: "die Straße")
        item.typed = "die strasse"
        item.diktat = DiktatScorer.score(reference: item.expected, typed: item.typed, firstWordCaseFree: false)
        item.corrected = "die Straße"
        let back = try JSONDecoder().decode(HoerenItem.self, from: JSONEncoder().encode(item))
        #expect(back.corrected == "die Straße" && back.typed == "die strasse" && back.diktat?.isPerfect == false)
        // Nil is left out of the blob, so rounds without a second try encode as before.
        var plain = HoerenItem(id: 0, expected: "x", spoken: "x")
        plain.corrected = nil
        let json = String(decoding: try JSONEncoder().encode(plain), as: UTF8.self)
        #expect(!json.contains("corrected"))
    }

    @Test func deckRoundsStayOutOfTheProfilePerLevel() {
        var round = HoerenRoundRecord(kind: .diktat, date: Self.now)
        round.levelRaw = "A1"
        round.sourceRaw = DiktatWordSource.sourceRaw(deck: UUID())
        var item = HoerenItem(id: 0, expected: "das Haus", spoken: "das Haus")
        item.diktat = DiktatScorer.score(reference: "das Haus", typed: "das Haus", firstWordCaseFree: false)
        round.setItems([item])
        let stats = HoerenStats(rounds: [round])
        #expect(stats.diktatWords == 2 && stats.wordsByLevel["A1"] == nil)
    }
}
