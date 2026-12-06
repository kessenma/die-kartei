//
//  VerbPrepositionReviewView+Platform.swift
//  german-ai-flashcards
//
//  iOS's half of the Wiederholen screen: its review box is the SwiftData deck. The Android app
//  has a file of the same name that hands the screen its record-store box.
//

import SwiftUI
import SwiftData

extension VerbPrepositionReviewView {
    /// The SwiftData review box (`VerbPrepositionService.ReviewBox`).
    func makeBox() -> any VerbReviewBox {
        VerbPrepositionService.ReviewBox(context: modelContext)
    }
}

#Preview("Wiederholen") {
    NavigationStack {
        VerbPrepositionReviewView()
    }
    .inMemoryModelContainer(for: [SavedDeck.self, SavedCard.self, StudyDay.self])
}
