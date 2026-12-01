//
//  JobVocabSentences+Android.swift
//  DieKarteiCore (Android only; iOS's half is JobVocabAnalyzer+Platform.swift)
//
//  The sentences of one line of a posting. Android has no NLTokenizer: a sentence ends at
//  . ! ? (with any closing quote or bracket) before a space and a capital letter or digit, so
//  „z. B. nach“ and „ca. 3“ mostly stay whole and „4.000 €“ never breaks.
//

import Foundation

enum JobVocabSentences {
    static func split(_ line: String) -> [String] {
        var out: [String] = []
        var current = ""
        let chars = Array(line)
        var i = 0
        while i < chars.count {
            let c = chars[i]
            current.append(c)
            if c == "." && Self.endsAbbreviation(current) {
                i += 1
                continue
            }
            if c == "." || c == "!" || c == "?" {
                var j = i + 1
                while j < chars.count, "\"“”„'’)]»«".contains(chars[j]) {
                    current.append(chars[j])
                    j += 1
                }
                var k = j
                while k < chars.count, chars[k] == " " { k += 1 }
                if k > j, k < chars.count, chars[k].isUppercase || chars[k].isNumber || "„\"(".contains(chars[k]) {
                    let sentence = current.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !sentence.isEmpty { out.append(sentence) }
                    current = ""
                    i = k
                    continue
                }
                i = j
                continue
            }
            i += 1
        }
        let rest = current.trimmingCharacters(in: .whitespacesAndNewlines)
        if !rest.isEmpty { out.append(rest) }
        return out
    }

    /// The common job-ad abbreviations, lowercased, without their full stop.
    static let abbreviations: Set<String> = [
        "ca", "bzw", "inkl", "evtl", "ggf", "usw", "etc", "vgl", "nr", "std", "dr", "prof", "max", "min",
        "mind", "zzgl", "abs", "tel", "str", "bspw", "u.a", "z.b", "d.h", "o.ä", "u.ä", "s.u", "s.o",
    ]

    /// `text` (with its full stop last) ends in a single letter („z.“, „B.“) or a known
    /// abbreviation („ca.“, „inkl.“, „z.B.“), so the stop doesn't end the sentence.
    static func endsAbbreviation(_ text: String) -> Bool {
        let body = text.dropLast()
        var word = ""
        for c in body.reversed() {
            guard c.isLetter || c == "." else { break }
            word.insert(c, at: word.startIndex)
        }
        guard !word.isEmpty else { return false }
        if word.count == 1 { return true }
        return abbreviations.contains(word.lowercased())
    }
}
