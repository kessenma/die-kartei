//
//  WrittenAnswerCheck.swift
//  german-ai-flashcards
//
//  Checks a written answer against a card: the one rule the Schreiben face uses for typed (or
//  Scribbled) text, shared with Android (DieKarteiCore). docs/WRITING_RECALL.md ▸ The checker.
//
//  - Both sides are normalised the same way: Unicode NFC, typographic quotes folded, whitespace
//    trimmed and collapsed, sentence-final punctuation dropped. Case, umlauts and ß are kept.
//  - One verdict per answer, worst first: a different word; then the article (missing, wrong);
//    then the word's own slip (ending, spelling, umlaut/ß, capital). The word's slip is kept apart
//    in `wordVerdict`, so "der Berechtigung" can say "article wrong" and still know the word was
//    right.
//  - Ä is not A and ß is not ss (the Spiele and Diktat rule): `umlautEszett` counts as a miss.
//  - The checker never says "wrong German". A different word is "not the card's word"; the
//    learner still taps the rating, and a synonym the card doesn't list is theirs to call.
//  - Alternatives come from the card's German itself ("A / B", "A; B", "(sich) erinnern"); a
//    verb's principal parts ("gehen / ging / ist gegangen") are not alternatives.
//  - A phrase never gets an article (`CardKind`): it is compared whole.
//
//  Not to be confused with the cloze (`ClozeSession`): that is "Fix your sentences".
//

import Foundation

/// What a written answer came to.
nonisolated enum WrittenVerdict: String, Codable, Hashable, Sendable, CaseIterable {
    case right
    /// Right letters, a capital wrong ("berechtigung"). Counts as right (Kyle, 2026-12-04): the
    /// reveal adds a reminder (`WriteFaceRules.capitalNote`).
    case capitalOnly
    /// Right apart from ä/ö/ü/ß ("Strasse", "schon" for "schön").
    case umlautEszett
    /// Right stem, another ending ("Berechtigungen").
    case ending
    /// A letter or two off in a long word ("Bereitstelung").
    case spelling
    /// The noun without der / die / das, when the card asked for it.
    case articleMissing
    /// Another article ("der Berechtigung").
    case articleWrong
    /// Not the card's word.
    case differentWord
    /// Can't be told safely (the card's German has placeholders like etw. or jdn.).
    case unsure
    /// Nothing written.
    case empty

    /// Lower is better: picks the closest of several accepted forms.
    var severity: Int {
        switch self {
        case .right: 0
        case .capitalOnly: 1
        case .umlautEszett: 2
        case .ending: 3
        case .spelling: 4
        case .articleMissing, .articleWrong: 5
        case .unsure: 6
        case .differentWord: 7
        case .empty: 8
        }
    }

    /// The rating the face pre-selects. The learner still taps the rating row.
    var suggestion: WrittenSuggestion {
        switch self {
        case .right, .capitalOnly: .knew
        case .unsure: .yourCall
        case .umlautEszett, .ending, .spelling, .articleMissing, .articleWrong, .differentWord, .empty: .didntKnow
        }
    }
}

/// What the face suggests on the rating row.
nonisolated enum WrittenSuggestion: String, Hashable, Sendable {
    case knew, didntKnow, yourCall
}

/// What a card accepts as its written answer.
nonisolated struct WrittenAnswerExpected: Hashable, Sendable {
    /// Accepted forms without an article; the card's own first.
    var forms: [String]
    /// der / die / das the answer must carry; nil when none is asked (verbs, phrases, a gap).
    var article: String?
    /// The answer opens a sentence, so its first letter may be either case.
    var firstLetterFree = false
    /// Compared whole: never split into article + word.
    var isPhrase = false

    /// The answer as the reveal shows it: "die Berechtigung".
    var display: String {
        let word = forms.first ?? ""
        guard let article else { return word }
        return "\(article) \(word)"
    }
}

/// One checked answer.
nonisolated struct WrittenAnswerResult: Hashable, Sendable {
    var verdict: WrittenVerdict
    /// The word's own verdict, apart from the article ("der Berechtigung": `.right`).
    var wordVerdict: WrittenVerdict
    /// The answer as normalised.
    var typed: String
    /// The accepted form it was closest to.
    var closestForm: String
    /// The article the learner wrote, lowercased, when they wrote one.
    var typedArticle: String?
}

nonisolated enum WrittenAnswerCheck {

    // MARK: - Normalising

    /// NFC, typographic quotes folded, whitespace trimmed and collapsed, sentence-final
    /// punctuation dropped. Case, umlauts and ß stay as written.
    static func normalize(_ text: String) -> String {
        var out = ""
        var pendingSpace = false
        for ch in text.precomposedStringWithCanonicalMapping {
            if ch.isWhitespace {
                pendingSpace = !out.isEmpty
                continue
            }
            if pendingSpace { out.append(" "); pendingSpace = false }
            out.append(quoteFold[ch] ?? ch)
        }
        while let last = out.last, finalPunctuation.contains(last) || last == " " { out.removeLast() }
        return out
    }

    private static let quoteFold: [Character: Character] = [
        "„": "\"", "“": "\"", "”": "\"", "«": "\"", "»": "\"", "″": "\"",
        "‚": "'", "‘": "'", "’": "'", "‹": "'", "›": "'", "`": "'", "´": "'", "′": "'",
    ]
    private static let finalPunctuation: Set<Character> = [".", "!", "?", ",", ";", ":", "…"]

    // MARK: - What a card accepts

    /// The accepted answer for a card. `asksArticle` is the face's choice (a noun on the English
    /// cue); it only takes effect for a single noun with der / die / das.
    static func expected(german: String, article: String?, wordType: String?, asksArticle: Bool) -> WrittenAnswerExpected {
        let listed = alternatives(german)
        // A phrase when tagged one, or when any listed form is several words once an older card's
        // split-off article is back in front ("Meinung sein" + der). "(sich) erinnern" is a verb.
        let whole = listed.count == 1 ? [CardKind.joined(listed[0], article: article)] : listed
        let isPhrase = wordType == CardKind.phrase || whole.contains { form in
            let v = variants(of: normalize(form)); return !v.isEmpty && v.allSatisfy { CardKind.isPhrase($0) }
        }
        if isPhrase {
            var forms: [String] = []
            for form in whole.flatMap({ variants(of: normalize($0)) }) where !forms.contains(form) { forms.append(form) }
            return WrittenAnswerExpected(forms: forms.isEmpty ? [normalize(german)] : forms, article: nil, isPhrase: true)
        }
        var forms: [String] = []
        var listedArticle: String?
        for alternative in listed {
            let split = CardKind.split(alternative)
            if listedArticle == nil { listedArticle = split.article }
            for form in variants(of: cleaned(split.word)) where !forms.contains(form) { forms.append(form) }
        }
        if forms.isEmpty { forms = [normalize(german)] }
        let stored = article?.trimmingCharacters(in: .whitespaces).lowercased()
        let cardArticle = (stored?.isEmpty == false ? stored : nil) ?? listedArticle
        let asked = asksArticle && cardArticle.map(isArticle) == true ? cardArticle : nil
        return WrittenAnswerExpected(forms: forms, article: asked)
    }

    /// The forms the card's German lists: "A / B", "A; B". A verb's principal parts or a noun with
    /// its plural ("der Tisch / die Tische (pl)") are one entry, not alternatives.
    static func alternatives(_ german: String) -> [String] {
        let text = german.trimmingCharacters(in: .whitespacesAndNewlines)
        if let listed = CardKind.listedForms(text) { return [listed.headword] }
        let parts = text.split(whereSeparator: { $0 == ";" || $0 == "/" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.count >= 2 && !$0.hasPrefix("-") && !$0.hasPrefix("–") }
        return parts.isEmpty ? [text] : parts
    }

    /// A word without what a sheet prints beside it: plural notation after a comma ("Tisch, -e"),
    /// a trailing note in brackets ("Kenntnisse (Pluralform)"), a "no plural" dash.
    static func cleaned(_ word: String) -> String {
        var tokens = normalize(word).split(separator: " ").map(String.init)
        if let comma = tokens.firstIndex(where: { $0.hasSuffix(",") }) {
            tokens = Array(tokens[...comma])
            tokens[comma].removeLast()
        }
        if tokens.count > 1, let last = tokens.last, last.hasSuffix(")"),
           let open = tokens.lastIndex(where: { $0.hasPrefix("(") }), open > 0 {
            tokens = Array(tokens[..<open])
        }
        tokens.removeAll { $0.allSatisfy { "—–-".contains($0) } }
        return tokens.joined(separator: " ")
    }

    /// "(sich) erinnern" → "sich erinnern" and "erinnern"; anything else as it is.
    static func variants(of form: String) -> [String] {
        guard form.contains("("),
              let open = form.firstIndex(of: "("), let close = form[open...].firstIndex(of: ")") else {
            return form.isEmpty ? [] : [form]
        }
        let inner = form[form.index(after: open)..<close]
        var with = form, without = form
        with.replaceSubrange(open...close, with: inner)
        without.replaceSubrange(open...close, with: "")
        return [normalize(with), normalize(without)].filter { !$0.isEmpty }
    }

    private static func isArticle(_ word: String) -> Bool {
        word.split(separator: "/").allSatisfy { ["der", "die", "das"].contains($0.trimmingCharacters(in: .whitespaces)) }
    }

    // MARK: - Checking

    static func check(_ typed: String, against expected: WrittenAnswerExpected) -> WrittenAnswerResult {
        let answer = normalize(typed)
        let fallback = expected.forms.first ?? ""
        guard !answer.isEmpty else {
            return WrittenAnswerResult(verdict: .empty, wordVerdict: .empty, typed: "", closestForm: fallback)
        }

        // Split a leading article off a noun answer; a phrase is never split.
        var word = answer
        var typedArticle: String?
        if !expected.isPhrase {
            let tokens = answer.split(separator: " ").map(String.init)
            let formWords = fallback.split(separator: " ").count
            if tokens.count == formWords + 1, DiktatScorer.isDeterminer(tokens[0]) {
                typedArticle = tokens[0].lowercased()
                word = tokens.dropFirst().joined(separator: " ")
            }
        }

        var best = (verdict: WrittenVerdict.differentWord, form: fallback)
        for form in expected.forms {
            let verdict = compare(word, with: form, firstLetterFree: expected.firstLetterFree || expected.isPhrase)
            if verdict.severity < best.verdict.severity { best = (verdict, form) }
        }

        var verdict = best.verdict
        if verdict != .differentWord, verdict != .unsure, let wanted = expected.article {
            let accepted = Set(wanted.split(separator: "/").map { $0.trimmingCharacters(in: .whitespaces) })
            if let typedArticle {
                if !accepted.contains(typedArticle) { verdict = .articleWrong }
            } else {
                verdict = .articleMissing
            }
        }
        return WrittenAnswerResult(verdict: verdict, wordVerdict: best.verdict, typed: answer,
                                   closestForm: best.form, typedArticle: typedArticle)
    }

    /// One answer against one accepted form, both normalised.
    static func compare(_ typed: String, with form: String, firstLetterFree: Bool) -> WrittenVerdict {
        if typed == form { return .right }
        if firstLetterFree, firstLetterFolded(typed) == firstLetterFolded(form) { return .right }
        if hasPlaceholder(form) { return .unsure }
        if typed.lowercased() == form.lowercased() { return .capitalOnly }

        let typedWords = typed.split(separator: " ").map(String.init)
        let formWords = form.split(separator: " ").map(String.init)
        if typedWords.count > 1 || formWords.count > 1 {
            guard typedWords.count == formWords.count else {
                return isNearMiss(typed, form) ? .spelling : .differentWord
            }
            // Word by word: the worst slip names the answer.
            var worst = WrittenVerdict.right
            for (index, pair) in zip(typedWords, formWords).enumerated() {
                let one = word(pair.0, pair.1, firstLetterFree: index == 0 && firstLetterFree)
                if one.severity > worst.severity { worst = one }
            }
            return worst
        }
        return word(typed, form, firstLetterFree: firstLetterFree)
    }

    private static func word(_ typed: String, _ form: String, firstLetterFree: Bool) -> WrittenVerdict {
        if typed == form { return .right }
        if firstLetterFree, firstLetterFolded(typed) == firstLetterFolded(form) { return .right }
        if typed.lowercased() == form.lowercased() { return .capitalOnly }
        if isPluralForm(typed, form) { return .ending }
        if DiktatScorer.umlautKey(typed) == DiktatScorer.umlautKey(form) { return .umlautEszett }
        if DiktatScorer.isEndingOnly(DiktatScorer.foldKey(form), DiktatScorer.foldKey(typed)) { return .ending }
        if isNearMiss(typed, form) { return .spelling }
        return .differentWord
    }

    /// The first letter lowercased: "Gehen" and "gehen" agree at the start of a sentence.
    private static func firstLetterFolded(_ s: String) -> String {
        guard let first = s.first else { return s }
        return first.lowercased() + s.dropFirst()
    }

    /// The card's German holds a placeholder (etw., jdn., …) or brackets: a strict check could
    /// call a fine answer wrong.
    private static func hasPlaceholder(_ form: String) -> Bool {
        if form.contains("(") || form.contains("…") || form.contains("...") { return true }
        let words = Set(form.lowercased().split(separator: " ").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ".")) })
        return !words.isDisjoint(with: ["etw", "jdn", "jdm", "jds", "jmd", "jmdn", "jmdm", "sth", "sb"])
    }

    /// The card's word in another number (Q8, Kyle 2026-12-04): "Entwicklerinnen" for
    /// "Entwicklerin" (and back), -nis/-nisse, -um/-us/-on/-a to -en or -a (Museum/Museen,
    /// Thema/Themen, Praktikum/Praktika), and a noun whose plural adds an umlaut (Mutter/Mütter,
    /// Garten/Gärten). Shorter endings (-e, -en, -er, -s) are `DiktatScorer.isEndingOnly`'s.
    /// Not here: Entwickler for Entwicklerin (another person, not another ending).
    static func isPluralForm(_ typed: String, _ form: String) -> Bool {
        let a = typed.lowercased(), b = form.lowercased()
        guard a != b else { return false }
        func pair(_ one: String, _ other: String) -> Bool {
            // -in / -innen, -nis / -nisse
            if one.hasSuffix("in"), one.count >= 5, other == one + "nen" { return true }
            if one.hasSuffix("nis"), one.count >= 5, other == one + "se" { return true }
            // -um / -us / -on → -en or -a; -a → -en
            for tail in ["um", "us", "on"] where one.hasSuffix(tail) && one.count >= 5 {
                let stem = String(one.dropLast(2))
                if other == stem + "en" || other == stem + "a" { return true }
            }
            if one.hasSuffix("a"), one.count >= 4, other == String(one.dropLast()) + "en" { return true }
            return false
        }
        if pair(a, b) || pair(b, a) { return true }
        // A noun's umlaut plural written for the card's singular: the same letters once ä/ö/ü are
        // folded, at most a short ending added, and the answer holding more umlauts than the card
        // (Mutter/Mütter, Garten/Gärten, Hand/Hände). The other way round (an umlaut dropped:
        // Madchen, Strasse) stays an umlaut slip (invariant 9): no lexicon tells the two apart.
        guard let first = form.first, first.isUppercase else { return false }
        let umlauts: Set<Character> = ["ä", "ö", "ü"]
        let typedKey = DiktatScorer.foldKey(a), formKey = DiktatScorer.foldKey(b)
        guard typedKey.hasPrefix(formKey),
              ["", "e", "er", "en", "n"].contains(String(typedKey.dropFirst(formKey.count))) else { return false }
        return a.filter { umlauts.contains($0) }.count > b.filter { umlauts.contains($0) }.count
    }

    /// One letter off in a word of six or more letters, two in one of ten or more: a typo, not a
    /// different word. Shorter words differ by a letter all the time (Tisch, Fisch).
    static func isNearMiss(_ typed: String, _ form: String) -> Bool {
        let a = Array(DiktatScorer.foldKey(typed)), b = Array(DiktatScorer.foldKey(form))
        let length = b.count
        guard length >= 6 else { return false }
        let allowed = length >= 10 ? 2 : 1
        guard abs(a.count - b.count) <= allowed else { return false }
        return editDistance(a, b) <= allowed
    }

    static func editDistance(_ a: [Character], _ b: [Character]) -> Int {
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var previous = Array(0...b.count)
        var current = [Int](repeating: 0, count: b.count + 1)
        for i in 1...a.count {
            current[0] = i
            for j in 1...b.count {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
            }
            swap(&previous, &current)
        }
        return previous[b.count]
    }
}
