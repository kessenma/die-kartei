import Foundation

// Shared with the Android app (DieKarteiCore/core_files.txt). Moved out of KasusEndings.swift.

/// A cell of the endings table (`CaseEndingsTable`): the case row and the gender column.
nonisolated struct KasusTableCell: Hashable {
    let kasus: GrammarCase
    let genus: Gender
}
