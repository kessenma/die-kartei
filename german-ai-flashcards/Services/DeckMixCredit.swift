//
//  DeckMixCredit.swift
//  german-ai-flashcards
//
//  A session over cards from several decks (a deck mix, a Schreibblatt's words) split back into
//  one result per deck, so every deck's stats and Leitner count move as if it had been studied
//  alone. iOS's `CardDeckView.creditDeckMix` and Android's card player both split this way.
//  Foundation only (DieKarteiCore).
//

import Foundation

nonisolated enum DeckMixCredit {

    /// One deck's part of the session.
    struct Share: Equatable, Sendable {
        var deckID: UUID
        var correct: Int
        var total: Int
        /// The missed cards by their place in the deck (`sortOrder`), as a single-deck result
        /// names them.
        var missedPositions: [Int]
    }

    /// The session's cards by deck. `studied`: the cards set out (SRS: the due ones; plain mode:
    /// the whole deal). `missed`: SRS lapses, or plain mode's wrong marks. `knew`: plain mode's
    /// marks. `deckOf` gives a card's deck when it is one that gets credited (a content deck;
    /// nil leaves the card studied and its deck as it was). `positions` is each credited deck's
    /// cards in their own order. Shares come out in deck-id order.
    static func shares(
        studied: Set<Int>,
        missed: Set<Int>,
        knew: [Int: Bool],
        isSRS: Bool,
        cardIDs: [UUID],
        deckOf: (Int) -> UUID?,
        positions: (UUID) -> [UUID: Int]
    ) -> [Share] {
        var indicesByDeck: [UUID: [Int]] = [:]
        for index in studied.sorted() where cardIDs.indices.contains(index) {
            guard let deck = deckOf(index) else { continue }
            indicesByDeck[deck, default: []].append(index)
        }
        return indicesByDeck.keys.sorted { $0.uuidString < $1.uuidString }.map { deck in
            let indices = indicesByDeck[deck] ?? []
            let places = positions(deck)
            let missedHere = indices.filter(missed.contains)
            let correct = isSRS
                ? indices.count - missedHere.count
                : indices.filter { knew[$0] == true }.count
            return Share(deckID: deck, correct: max(0, correct), total: indices.count,
                         missedPositions: missedHere.compactMap { places[cardIDs[$0]] }.sorted())
        }
    }

    /// A share's part of the session's time, by its cards.
    static func seconds(_ duration: Int, share: Int, of total: Int) -> Int {
        total > 0 ? duration * share / total : 0
    }

    /// The label a share's result row carries.
    static func label(share: Int, of total: Int) -> String {
        "Mix · \(share) of \(total) cards"
    }
}
