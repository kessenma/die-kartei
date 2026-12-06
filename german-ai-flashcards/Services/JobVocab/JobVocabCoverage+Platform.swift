//
//  JobVocabCoverage+Platform.swift
//  german-ai-flashcards (iOS)
//
//  The deck words from SwiftData. Android builds `JobVocabDeckWords(germanWords:)` from its records.
//

import Foundation
import SwiftData

extension JobVocabDeckWords {
    /// Every card of every deck a learner studies (not the Goethe or grammar bookkeeping decks).
    @MainActor
    static func from(_ decks: [SavedDeck]) -> JobVocabDeckWords {
        JobVocabDeckWords(germanWords: decks.filter(\.isBrowsableContent).flatMap { $0.cards.map(\.germanWord) })
    }

    @MainActor
    static func fetch(in context: ModelContext) -> JobVocabDeckWords {
        from((try? context.fetch(FetchDescriptor<SavedDeck>())) ?? [])
    }
}
