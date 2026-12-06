import SwiftUI
@testable import DieKarteiCore

// Android's half of the setup screen (SchreibblattSetupView.swift, shared with iOS): the store.
// Bilder · Pictures (word pictures while writing) is iOS-only for now: no section, no knobs.

extension SchreibblattSetupView {
    /// Save sheets just made.
    func insert(_ sheets: [SchreibblattSheet]) {
        SchreibblattShelf.shared.insert(sheets)
    }

    /// A deck's name, for a set made from one deck.
    func deckTitle(_ id: UUID) -> String? {
        SchreibblattShelf.shared.deckTitle(id)
    }

    /// Bilder · Pictures: not on Android yet (docs/SCHREIBBLATT.md ▸ Bilder).
    var picturesSection: some View { EmptyView() }

    func applyPictureKnobs(to sheet: SchreibblattSheet) {}
}
