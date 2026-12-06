//
//  WorksheetStrayNouns.swift
//  german-ai-flashcards
//
//  The tutor checks' stray-noun gate, on its own so the Schreiben check can run it on Android
//  (DieKarteiCore) without the worksheet parser: a correction that brings in a noun the item
//  never mentions ("mit Eiern" for "ein Brot") is the tutor guessing. Used by
//  `WorksheetTutorCheck` and `WritingTutorCheck`. Foundation only.
//

import Foundation

nonisolated enum WorksheetStrayNouns {
    /// A word: a letter or digit, then letters, digits, apostrophes and hyphens
    /// (`WorksheetText.words`).
    static let wordPattern = #"[\p{L}\p{N}][\p{L}\p{N}'’-]*"#

    private static let wordRegex = try? NSRegularExpression(pattern: wordPattern)

    static func words(in text: String) -> [String] {
        let ns = text as NSString
        return (wordRegex?.matches(in: text, range: NSRange(location: 0, length: ns.length)) ?? [])
            .map { ns.substring(with: $0.range) }
    }

    /// Capitalised words of a correction (past its first word, which may just start the sentence)
    /// that no word of the context shares a stem with: "Eiern" when the item is about "Brot".
    static func find(in correction: String, context: [String]) -> [String] {
        let found = Self.words(in: correction)
        let known = context.flatMap { Self.words(in: $0).map { $0.lowercased() } }
        return found.dropFirst().filter { word in
            guard word.first?.isUppercase == true, word.count >= 3 else { return false }
            let lower = word.lowercased()
            return !known.contains { other in
                let shared = zip(lower, other).prefix { $0 == $1 }.count
                return shared >= min(4, min(lower.count, other.count))
            }
        }
    }
}
