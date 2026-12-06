import Foundation

// Shared with the Android app (DieKarteiCore/core_files.txt). Moved out of VocabListParser.swift.

/// What part of speech a word is.
///
/// `rawValue` is exactly the string `VocabCard.wordType` and `SavedCard.wordType` store, which is
/// what `WordTypeFilter` (`Features/Home/HomeView.swift`), `WiktionaryValidator.evaluate` and
/// `GoetheWordType.normalize` read. Renaming a case silently changes what those screens filter on,
/// so a test pins the four strings.
nonisolated enum WordClass: String, CaseIterable, Identifiable, Codable {
    case noun, verb, adjective, adverb

    var id: String { rawValue }

    /// The label the app shows, in the German the rest of the grammar screens use.
    var german: String {
        switch self {
        case .noun: "Nomen"
        case .verb: "Verb"
        case .adjective: "Adjektiv"
        case .adverb: "Adverb"
        }
    }
}
