//
//  WrittenAnswerDiff.swift
//  german-ai-flashcards
//
//  The letters a written answer got wrong, for the Schreiben face's reveal (Kyle, 2026-12-04:
//  show what was misspelled). A character-level alignment of the typed answer against the
//  accepted form (edit distance, case and umlauts as written), merged into runs so a long word
//  or a phrase stays readable. Pure and shared with Android (DieKarteiCore). Display only: the
//  verdict and the rating come from `WrittenAnswerCheck`.
//

import Foundation

/// One run of the typed answer against the card's form.
nonisolated struct LetterDiffPart: Hashable, Sendable {
    enum Kind: String, Hashable, Sendable {
        /// Written as the card has it.
        case same
        /// Written, but another letter belongs here (`expected`).
        case wrong
        /// Not written: the card's letters (`text`) belong here.
        case missing
        /// Written, but the card has nothing here.
        case extra
    }

    var kind: Kind
    /// The learner's letters (same, wrong, extra) or the card's (missing).
    var text: String
    /// For `wrong`: the card's letters in that place.
    var expected: String? = nil
}

nonisolated enum WrittenAnswerDiff {

    /// The typed text against the expected text, letter by letter, in runs. Case counts (a
    /// lowercase noun shows its first letter as wrong), as do ä, ö, ü and ß.
    static func letters(typed: String, expected: String) -> [LetterDiffPart] {
        let a = Array(typed), b = Array(expected)
        let n = a.count, m = b.count
        // Edit distance table.
        var d = [[Int]](repeating: [Int](repeating: 0, count: m + 1), count: n + 1)
        for i in 0...n { d[i][0] = i }
        for j in 0...m { d[0][j] = j }
        if n > 0, m > 0 {
            for i in 1...n {
                for j in 1...m {
                    let cost = a[i - 1] == b[j - 1] ? 0 : 1
                    d[i][j] = min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + cost)
                }
            }
        }
        // Walk back: a match first, then a substitution, then an extra or a missing letter.
        var steps: [LetterDiffPart] = []
        var i = n, j = m
        while i > 0 || j > 0 {
            if i > 0, j > 0, a[i - 1] == b[j - 1], d[i][j] == d[i - 1][j - 1] {
                steps.append(LetterDiffPart(kind: .same, text: String(a[i - 1])))
                i -= 1; j -= 1
            } else if i > 0, j > 0, d[i][j] == d[i - 1][j - 1] + 1 {
                steps.append(LetterDiffPart(kind: .wrong, text: String(a[i - 1]), expected: String(b[j - 1])))
                i -= 1; j -= 1
            } else if i > 0, d[i][j] == d[i - 1][j] + 1 {
                steps.append(LetterDiffPart(kind: .extra, text: String(a[i - 1])))
                i -= 1
            } else {
                steps.append(LetterDiffPart(kind: .missing, text: String(b[j - 1])))
                j -= 1
            }
        }
        return merged(steps.reversed())
    }

    /// Neighbouring parts of one kind as one run.
    static func merged(_ parts: [LetterDiffPart]) -> [LetterDiffPart] {
        var out: [LetterDiffPart] = []
        for part in parts {
            if let last = out.last, last.kind == part.kind {
                out[out.count - 1].text += part.text
                if part.kind == .wrong { out[out.count - 1].expected = (last.expected ?? "") + (part.expected ?? "") }
            } else {
                out.append(part)
            }
        }
        return out
    }

    /// The diff the reveal shows under a checked answer, or nil when there is nothing to mark
    /// (right, nothing written) or the answer is too far off for letters to help (another word,
    /// a card that can't be checked exactly). The article is its own part: missing, wrong or same.
    static func forResult(_ result: WrittenAnswerResult, expected: WrittenAnswerExpected) -> [LetterDiffPart]? {
        let close: Set<WrittenVerdict> = [.capitalOnly, .umlautEszett, .ending, .spelling]
        guard close.contains(result.wordVerdict) || result.verdict == .articleMissing && result.wordVerdict == .right
                || result.verdict == .articleWrong && result.wordVerdict == .right
        else { return nil }

        var typedWord = result.typed
        var typedArticle: String?
        if result.typedArticle != nil, let space = typedWord.firstIndex(of: " ") {
            typedArticle = String(typedWord[..<space])
            typedWord = String(typedWord[typedWord.index(after: space)...])
        }

        var parts: [LetterDiffPart] = []
        if let wanted = expected.article {
            let accepted = Set(wanted.split(separator: "/").map { $0.trimmingCharacters(in: .whitespaces) })
            let first = wanted.split(separator: "/").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? wanted
            if let typedArticle {
                if accepted.contains(typedArticle.lowercased()) {
                    parts.append(LetterDiffPart(kind: .same, text: typedArticle + " "))
                } else {
                    parts.append(LetterDiffPart(kind: .wrong, text: typedArticle, expected: first))
                    parts.append(LetterDiffPart(kind: .same, text: " "))
                }
            } else {
                parts.append(LetterDiffPart(kind: .missing, text: first + " "))
            }
        } else if let typedArticle {
            // An article written into a gap is set aside by the checker: shown as written.
            parts.append(LetterDiffPart(kind: .same, text: typedArticle + " "))
        }
        parts += letters(typed: typedWord, expected: result.closestForm)
        let out = merged(parts)
        return out.contains(where: { $0.kind != .same }) ? out : nil
    }

    /// Plain words for the marked runs, for the line under the answer and for VoiceOver:
    /// "i, not e · missing l". At most `limit` runs, then "and more".
    static func summary(_ parts: [LetterDiffPart], limit: Int = 4) -> String {
        let marked = parts.filter { $0.kind != .same }
        var words = marked.prefix(limit).map { part -> String in
            switch part.kind {
            case .wrong: "\(shown(part.expected ?? "")), not \(shown(part.text))"
            case .missing: "missing \(shown(part.text))"
            case .extra: "extra \(shown(part.text))"
            case .same: ""
            }
        }
        if marked.count > limit { words.append("and more") }
        return words.joined(separator: " · ")
    }

    /// A run as the summary names it: a space is "a space", letters in quotes stay readable.
    private static func shown(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return "a space" }
        return trimmed
    }
}
