//
//  SongVocab+Platform.swift
//  german-ai-flashcards
//
//  iOS's half of the song coverage (SongVocab.swift): what counts as known, read from SwiftData.
//  Android reads the same from its record store (SongLibrary.knownWords).
//

import Foundation
import SwiftData

extension SongVocab {
    /// What counts as known: every card of the learner's own decks, and each Goethe word studied
    /// at least once in the Wortschatz box (not the ones still waiting in it).
    @MainActor
    static func knownWords(in context: ModelContext) -> JobVocabDeckWords {
        let decks = (try? context.fetch(FetchDescriptor<SavedDeck>())) ?? []
        var words: [String] = []
        for deck in decks {
            if deck.isBrowsableContent {
                words.append(contentsOf: deck.cards.map(\.germanWord))
            } else if deck.kind == .goetheSRS {
                words.append(contentsOf: deck.cards.filter { $0.totalReviews > 0 }.map(\.germanWord))
            }
        }
        return JobVocabDeckWords(germanWords: words)
    }
}
