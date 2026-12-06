//
//  SchreibblattSetupView+Platform.swift
//  german-ai-flashcards
//
//  iOS's half of the setup screen (SchreibblattSetupView.swift, shared with Android): the store,
//  and Bilder · Pictures (`SchreibblattPictureOptions`), which Android doesn't have yet.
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

    /// Bilder · Pictures: the switch, the live settings and the knobs a new sheet freezes.
    var picturesSection: some View {
        SchreibblattPictureOptions(words: words, hideGerman: hideGerman)
    }

    /// Freeze the picture knobs on a new sheet: the Vorlage's picture column, Abruf's prompt. Only
    /// with Bilder on; a sheet made with it off has neither.
    func applyPictureKnobs(to sheet: SchreibblattSheet) {
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: SchreibblattPictureKeys.enabled) else { return }
        if sheet.hideGerman {
            sheet.recallCueRaw = SchreibblattRecallCue(raw: defaults.string(forKey: SchreibblattPictureKeys.recallCue)).rawValue
        } else {
            sheet.pictureColumn = defaults.bool(forKey: SchreibblattPictureKeys.column)
        }
    }
}
