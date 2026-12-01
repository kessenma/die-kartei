import SwiftUI
import SwiftData

extension CardDeckView {

    // MARK: - Deck mix

    /// Splits a finished deck-mix session by deck and saves each deck's share, so every deck's
    /// stats and Leitner count move as if it had been studied alone. Does nothing outside a mix.
    /// Counts the way `quizSummaryTally` does: SRS modes the distinct cards set out for review
    /// and their lapses, plain mode the whole deal and its right/wrong marks.
    func creditDeckMix(mode: FlashcardStyle) {
        guard isDeckMix else { return }
        let studied = isSRSMode ? Set(ankiDueIndices) : Set(cards.indices)
        let missed = isSRSMode ? sessionLapses : Set(cardResults.filter { !$0.value }.keys)

        var decks: [UUID: SavedDeck] = [:]
        for index in studied where savedCards.indices.contains(index) {
            // A mix only ever holds content decks. A practice set (a Schreibblatt's words) can hold
            // a word from the Goethe box or another SRS holder, whose results are its own sessions'
            // clock; those cards are studied, and their deck left as it was.
            guard let deck = savedCards[index].deck, deck.isBrowsableContent else { continue }
            decks[deck.id] = deck
        }

        // The split is the shared `DeckMixCredit` (Android's card player splits the same way).
        let shares = DeckMixCredit.shares(
            studied: studied,
            missed: missed,
            knew: cardResults,
            isSRS: isSRSMode,
            cardIDs: savedCards.map(\.id),
            deckOf: { index in
                guard let deck = savedCards[index].deck, deck.isBrowsableContent else { return nil }
                return deck.id
            },
            positions: { id in
                // A single-deck result names missed cards by their place in the deck.
                Dictionary(
                    (decks[id]?.cards ?? []).sorted { $0.sortOrder < $1.sortOrder }.enumerated().map { ($1.id, $0) },
                    uniquingKeysWith: { first, _ in first }
                )
            }
        ).compactMap { share -> DeckMixShare? in
            guard let deck = decks[share.deckID] else { return nil }
            return DeckMixShare(deck: deck, correct: share.correct, total: share.total,
                                missedIndices: share.missedPositions)
        }
        DeckStore(modelContext: modelContext).saveDeckMixResults(shares, durationSeconds: elapsedSeconds, mode: mode)
    }
}
