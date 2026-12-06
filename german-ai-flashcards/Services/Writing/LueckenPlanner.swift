//
//  LueckenPlanner.swift
//  german-ai-flashcards
//
//  Lückentext: where the gap goes in a card's example sentence, or nil when it can't go anywhere
//  safely. Pure and shared with Android (DieKarteiCore). docs/WRITING_RECALL.md ▸ The gap.
//
//  The rule is strict on purpose (the brief: never invent an answer, reject what is unsure):
//
//  - The target is the card's own word as printed (a noun without its article, a verb's
//    infinitive, a Perfekt participle). It must stand in the sentence exactly once, as a whole
//    word: letters, digits, hyphens and apostrophes either side make it part of another word, so
//    "Haus" never hits "Hausaufgabe", "Rathaus" or "Haus-Tür".
//  - The target may not show up anywhere else either, not even inside another word: "Ich
//    arbeite bei der Arbeit" would hand over "Arbeit", so it gets no gap.
//  - Case must match, except the first letter of a word that opens the sentence ("Gehen ist
//    gesund." for "gehen").
//  - An article printed before the word stays printed: only the word is blanked, so the gap never
//    asks for an article.
//  - Both texts are NFC'd first, so a decomposed "ä" (a + U+0308) and a composed one are the same
//    letter, and the UTF-16 offsets (`NSRange` style, for the brief's data contract) and the
//    `String.Index` range describe the same span of the normalised sentence.
//
//  Named apart from `ClozeSession` / `ClozeCard`, which are "Fix your sentences".
//

import Foundation

/// A sentence with one span blanked.
nonisolated struct LueckenGap: Hashable, Sendable {
    /// The sentence, NFC.
    let sentence: String
    /// The blank's span in `sentence`, in UTF-16 code units (an `NSRange`'s location and length).
    let utf16Location: Int
    let utf16Length: Int
    /// The blank is the first word of a sentence: its first letter may be written either case.
    let opensSentence: Bool

    /// The blank's span as a Swift range of `sentence`.
    var range: Range<String.Index> {
        LueckenPlanner.stringRange(utf16Location: utf16Location, utf16Length: utf16Length, in: sentence)
            ?? sentence.startIndex..<sentence.startIndex
    }
    /// The words that go in the blank, exactly as printed.
    var answer: String { String(sentence[range]) }
    var before: String { String(sentence[..<range.lowerBound]) }
    var after: String { String(sentence[range.upperBound...]) }

    /// The sentence with the blank drawn in, for display and for a screen reader (`"blank"`).
    func blanked(_ blank: String = "_____") -> String { before + blank + after }
}

nonisolated enum LueckenPlanner {

    /// The gap for `target` in `sentence`, or nil when the sentence can't carry one safely.
    static func gap(in sentence: String, for target: String) -> LueckenGap? {
        let text = sentence.trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCanonicalMapping
        let word = target.trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCanonicalMapping
        let chars = Array(text), wanted = Array(word)
        guard !wanted.isEmpty, chars.count > wanted.count,
              wanted.contains(where: \.isLetter) else { return nil }

        // Every place the target's letters appear, whatever the case, inside words or not.
        var anywhere: [Int] = []
        var start = 0
        while start + wanted.count <= chars.count {
            if (0..<wanted.count).allSatisfy({ sameLetter(chars[start + $0], wanted[$0]) }) {
                anywhere.append(start)
            }
            start += 1
        }
        // Exactly once, and that once a whole word.
        guard anywhere.count == 1, let hit = anywhere.first else { return nil }
        let end = hit + wanted.count
        if hit > 0, isWordCharacter(chars[hit - 1]) { return nil }
        if end < chars.count, isWordCharacter(chars[end]) { return nil }

        // Case: exact, or only the first letter differs where a sentence begins.
        let opens = opensSentence(chars, at: hit)
        let exact = (0..<wanted.count).allSatisfy { chars[hit + $0] == wanted[$0] }
        let firstOnly = opens && chars[hit] != wanted[0]
            && (1..<wanted.count).allSatisfy { chars[hit + $0] == wanted[$0] }
        guard exact || firstOnly else { return nil }

        // Something has to be left around the blank.
        let rest = chars[..<hit] + chars[end...]
        guard rest.contains(where: \.isLetter) else { return nil }

        let lower = text.index(text.startIndex, offsetBy: hit)
        let upper = text.index(lower, offsetBy: wanted.count)
        let span = utf16Span(of: lower..<upper, in: text)
        return LueckenGap(sentence: text, utf16Location: span.location, utf16Length: span.length, opensSentence: opens)
    }

    /// A UTF-16 span (an `NSRange`'s numbers) as a range of `text`, or nil when it is out of
    /// bounds or cuts through a character (a surrogate pair, a letter and its combining mark).
    static func stringRange(utf16Location: Int, utf16Length: Int, in text: String) -> Range<String.Index>? {
        let utf16 = text.utf16
        guard utf16Location >= 0, utf16Length >= 0, utf16Location + utf16Length <= utf16.count else { return nil }
        let lower16 = utf16.index(utf16.startIndex, offsetBy: utf16Location)
        let upper16 = utf16.index(lower16, offsetBy: utf16Length)
        guard let lower = lower16.samePosition(in: text), let upper = upper16.samePosition(in: text) else { return nil }
        return lower..<upper
    }

    /// The UTF-16 span of a range of `text`: what an `NSRange` built from it would hold.
    static func utf16Span(of range: Range<String.Index>, in text: String) -> (location: Int, length: Int) {
        let utf16 = text.utf16
        let location = utf16.distance(from: utf16.startIndex, to: range.lowerBound)
        return (location, utf16.distance(from: range.lowerBound, to: range.upperBound))
    }

    // MARK: - Letters and words

    private static func sameLetter(_ a: Character, _ b: Character) -> Bool {
        a == b || a.lowercased() == b.lowercased()
    }

    /// Part of a word: a compound's other half, a hyphenated word, "geht's".
    static func isWordCharacter(_ c: Character) -> Bool {
        c.isLetter || c.isNumber || c == "-" || c == "'" || c == "’" || c == "\u{00AD}"
    }

    /// Nothing but opening quotes and brackets between the hit and the start of the text or the
    /// end of the sentence before it.
    private static func opensSentence(_ chars: [Character], at index: Int) -> Bool {
        var i = index - 1
        while i >= 0 {
            let c = chars[i]
            if c.isWhitespace || "„“\"‚‘'«»(–—".contains(c) { i -= 1; continue }
            return ".!?:".contains(c)
        }
        return true
    }
}
