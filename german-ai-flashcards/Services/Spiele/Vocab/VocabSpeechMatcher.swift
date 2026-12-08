//
//  VocabSpeechMatcher.swift
//  german-ai-flashcards
//
//  Ported from Google AI Edge Gallery (https://github.com/google-ai-edge/gallery),
//  XrLanguageTeacherSpeechMatcher.kt and XrLanguageTeacherTranscriptCursor.kt, Copyright 2026
//  Google LLC, Licensed under the Apache License, Version 2.0; modified for Die Kartei.
//
//  Did the learner say the word? Popper and Runner ask this of every partial transcript the
//  speech recognizer hands up. What it checks is "the recognizer heard the word", never
//  pronunciation, and the screens say so („Gehört“, not „richtig ausgesprochen“).
//
//  Changes from Gallery: German only (no kana, CJK or Thai paths), and German care:
//  - **Ä is not A.** Umlauts survive normalization, and swapping one for its base letter is never
//    forgiven by the fuzzy match, however long the word: „Mädchen“ is not „Madchen“ (the rule
//    `GameLetters` states for the other games). Other accents fold (Café = cafe).
//  - **ß counts as ss.** They sound the same, so which spelling a recognizer prints is not the
//    learner's doing („Straße“ = „Strasse“). The letter games keep ß apart because there the
//    learner spells; here the recognizer does.
//  - **The article toggle.** Off (the default): „Apfel“ counts for „der Apfel“, and so does
//    „die Apfel“. On: the article must come right before the noun, exactly (no fuzz on der/die/das,
//    which is the whole point of asking for it).
//  - Lenient for long words (Kyle's rule): 1 edit from 4 letters, 2 from 7, as in Gallery; and an
//    exact hit anywhere beats fuzzy ones, so „Hund“ pops the Hund sticker, not the Mund one.
//  - The transcript cursor keeps a word said once from being used twice (Gallery's watermark).
//

import Foundation

nonisolated enum VocabSpeechMatcher {

    /// One word to listen for: its normalized tokens and, for a noun, its article.
    struct Target: Hashable, Sendable {
        /// The word's normalized tokens without the article („apfel“; „e mail“ → ["e", "mail"]).
        let tokens: [String]
        /// „der“ / „die“ / „das“ when known.
        let article: String?
        /// Whether the article has to be heard right before the word.
        let requiresArticle: Bool

        var joined: String { tokens.joined(separator: " ") }
        /// Whether this target actually asks for an article (the toggle is on and one is known).
        var needsArticle: Bool { requiresArticle && article != nil }
    }

    enum Match: Int, Comparable, Sendable {
        case none = 0, fuzzy, exact
        static func < (a: Match, b: Match) -> Bool { a.rawValue < b.rawValue }
    }

    static let articles: Set<String> = ["der", "die", "das"]

    // MARK: - Normalization

    /// Lowercase, ß → ss, accents other than the umlauts folded, punctuation to single spaces.
    static func normalize(_ text: String) -> String {
        guard !text.isEmpty else { return "" }
        var out = ""
        var previousWasSpace = true
        for character in text.precomposedStringWithCanonicalMapping.lowercased() {
            for piece in fold(character) {
                if piece.isLetter || piece.isNumber {
                    out.append(piece)
                    previousWasSpace = false
                } else if !previousWasSpace {
                    out.append(" ")
                    previousWasSpace = true
                }
            }
        }
        if out.hasSuffix(" ") { out.removeLast() }
        return out
    }

    private static let keptMarks: Set<Character> = ["ä", "ö", "ü"]

    private static func fold(_ character: Character) -> String {
        if character == "ß" || character == "ẞ" { return "ss" }
        if keptMarks.contains(character) { return String(character) }
        let decomposed = String(character).decomposedStringWithCanonicalMapping
        var kept = String.UnicodeScalarView()
        for scalar in decomposed.unicodeScalars where !CharacterSet.nonBaseCharacters.contains(scalar) {
            kept.append(scalar)
        }
        return String(kept)
    }

    static func tokens(_ text: String) -> [String] {
        normalize(text).split(separator: " ").map(String.init)
    }

    // MARK: - Targets

    /// The target for a card. A German side that carries its own article („der Apfel“) has it
    /// split off, so the toggle works the same for those cards.
    static func target(german: String, article: String?, requiresArticle: Bool) -> Target {
        var words = tokens(german)
        var known = article.map(normalize).flatMap { articles.contains($0) ? $0 : nil }
        if words.count > 1, articles.contains(words[0]) {
            if known == nil { known = words[0] }
            words.removeFirst()
        }
        return Target(tokens: words, article: known, requiresArticle: requiresArticle)
    }

    // MARK: - Matching

    /// Edits forgiven for a word of `length` characters (Gallery's scale).
    static func allowedEdits(_ length: Int) -> Int {
        switch length {
        case 7...: 2
        case 4...: 1
        default:   0
        }
    }

    /// How well `heard` (normalized tokens) contains `target`.
    static func match(_ heard: [String], _ target: Target) -> Match {
        let width = target.tokens.count
        guard width > 0, heard.count >= width else { return .none }
        let wanted = target.joined
        let wantedCharacters = Array(wanted)
        let limit = allowedEdits(wantedCharacters.count)
        var best = Match.none
        for start in 0...(heard.count - width) {
            if target.needsArticle {
                guard start > 0, heard[start - 1] == target.article else { continue }
            }
            let slice = heard[start..<(start + width)].joined(separator: " ")
            if slice == wanted { return .exact }
            guard limit > 0, best == .none else { continue }
            let sliceCharacters = Array(slice)
            if abs(sliceCharacters.count - wantedCharacters.count) <= limit,
               distance(sliceCharacters, wantedCharacters, limit: limit) <= limit {
                best = .fuzzy
            }
        }
        return best
    }

    static func match(_ transcript: String, _ target: Target) -> Match {
        match(tokens(transcript), target)
    }

    /// The indexes of the targets heard in `transcript`. Exact hits win: when any target was heard
    /// exactly, fuzzy look-alikes among the others don't count.
    static func heard(in transcript: String, among targets: [Target]) -> [Int] {
        let heardTokens = tokens(transcript)
        guard !heardTokens.isEmpty else { return [] }
        let matches = targets.map { match(heardTokens, $0) }
        let best = matches.max() ?? .none
        guard best != .none else { return [] }
        return matches.indices.filter { matches[$0] == best }
    }

    /// Levenshtein distance where an umlaut can't be edited away: turning it into its base letter
    /// (or back), dropping it or adding one costs more than any word is ever forgiven. Ä is never A,
    /// whichever way the edit is counted („Madchen“ is a swap, or a deletion plus an insertion).
    static func distance(_ lhs: [Character], _ rhs: [Character], limit: Int = 2) -> Int {
        let umlautEdit = limit + 1
        func indel(_ c: Character) -> Int { keptMarks.contains(c) ? umlautEdit : 1 }
        var previous = [0]
        for c in rhs { previous.append(previous[previous.count - 1] + indel(c)) }
        guard !lhs.isEmpty else { return previous[rhs.count] }
        var current = Array(repeating: 0, count: rhs.count + 1)
        for i in 1...lhs.count {
            current[0] = previous[0] + indel(lhs[i - 1])
            if !rhs.isEmpty {
                for j in 1...rhs.count {
                    let cost = substitutionCost(lhs[i - 1], rhs[j - 1], umlautSwap: umlautEdit)
                    current[j] = min(previous[j] + indel(lhs[i - 1]), current[j - 1] + indel(rhs[j - 1]),
                                     previous[j - 1] + cost)
                }
            }
            swap(&previous, &current)
        }
        return previous[rhs.count]
    }

    private static let umlautPairs: Set<String> = ["aä", "äa", "oö", "öo", "uü", "üu"]

    private static func substitutionCost(_ a: Character, _ b: Character, umlautSwap: Int) -> Int {
        if a == b { return 0 }
        return umlautPairs.contains(String([a, b])) ? umlautSwap : 1
    }

    // MARK: - The transcript watermark

    /// The part of a cumulative transcript nobody has used yet.
    struct Unconsumed: Equatable, Sendable {
        /// The last few unused tokens, joined, or "" when everything was used.
        var text: String
        var totalTokens: Int
        /// The watermark after this call: reset to 0 when the recognizer revised the transcript to
        /// fewer tokens than were used (a new utterance).
        var consumedTokens: Int
    }

    static func unconsumed(_ transcript: String, consumedTokens: Int,
                           maxTrailingTokens: Int = 6) -> Unconsumed {
        let all = tokens(transcript)
        guard !all.isEmpty else {
            return Unconsumed(text: "", totalTokens: 0, consumedTokens: consumedTokens)
        }
        let watermark = all.count < consumedTokens ? 0 : consumedTokens
        let text = all.count > watermark
            ? all.dropFirst(watermark).suffix(maxTrailingTokens).joined(separator: " ")
            : ""
        return Unconsumed(text: text, totalTokens: all.count, consumedTokens: watermark)
    }
}

/// Remembers how much of the recognizer's running transcript has been used, so a word said once
/// pops one sticker, and words said before a pause can't clear a sticker that arrives later.
nonisolated struct VocabTranscriptCursor: Sendable {
    private var consumedTokens = 0
    private var latestSeenTokens = 0

    /// A new recognition segment started: its transcript counts from zero.
    mutating func reset() {
        consumedTokens = 0
        latestSeenTokens = 0
    }

    /// After a pause: what was said so far is spent, matched or not.
    mutating func consumePending() {
        consumedTokens = max(consumedTokens, latestSeenTokens)
    }

    /// The unused words of `transcript` ("" when none), remembering how much was seen.
    mutating func takeUnconsumed(_ transcript: String) -> String {
        let extracted = VocabSpeechMatcher.unconsumed(transcript, consumedTokens: consumedTokens)
        consumedTokens = extracted.consumedTokens
        latestSeenTokens = extracted.totalTokens
        return extracted.text
    }

    /// The whole transcript last passed to `takeUnconsumed` matched: mark it used.
    mutating func consumeSeen() {
        consumedTokens = latestSeenTokens
    }
}
