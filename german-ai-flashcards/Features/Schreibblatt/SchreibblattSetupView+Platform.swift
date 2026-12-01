//
//  SchreibblattSetupView+Platform.swift
//  german-ai-flashcards
//
//  iOS's half of the setup screen (SchreibblattSetupView.swift, shared with Android): the store.
//

import SwiftData
import SwiftUI

extension SchreibblattSetupView {
    /// Save sheets just made.
    func insert(_ sheets: [SchreibblattSheet]) {
        sheets.forEach(modelContext.insert)
        try? modelContext.save()
    }

    /// A deck's name, for a set made from one deck.
    func deckTitle(_ id: UUID) -> String? {
        try? modelContext.fetch(FetchDescriptor<SavedDeck>(predicate: #Predicate { $0.id == id })).first?.topic
    }
}
