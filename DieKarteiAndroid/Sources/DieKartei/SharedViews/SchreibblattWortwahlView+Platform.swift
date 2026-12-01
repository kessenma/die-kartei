import SwiftUI
@testable import DieKarteiCore

// Android's half of Wörter wählen (SchreibblattWortwahlView.swift, shared with iOS): the
// cards, the games' stats and the finished sheets, read once from the record store.

extension SchreibblattWortwahlView {
    func readFacts() -> Facts {
        SchreibblattShelf.shared.wordFacts()
    }
}
