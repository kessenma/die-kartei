//
//  StoryWordLemmas+Android.swift
//  DieKarteiCore (Android only; iOS's half is StoryGlossaryHighlighter+Platform.swift)
//
//  The words of a text for the shared glossary matcher (StoryGlossaryHighlighter.swift). Android
//  has no NLTagger, so there are no lemmas: the matcher's word and ending passes still find
//  „Katzen“ for „die Katze“ and „geht“ for „gehen“, but not a strong verb's other stem („ging“).
//

import Foundation

enum StoryWordLemmas {
    /// The text's words in order: runs of letters and digits (an apostrophe or hyphen inside a
    /// word keeps it whole), no lemmas.
    static func words(in text: String) -> [(word: String, lemma: String?)] {
        var out: [(word: String, lemma: String?)] = []
        var current = ""
        let chars = Array(text)
        for (i, c) in chars.enumerated() {
            if c.isLetter || c.isNumber {
                current.append(c)
            } else if (c == "-" || c == "'" || c == "’"), !current.isEmpty, i + 1 < chars.count,
                      chars[i + 1].isLetter {
                current.append(c)
            } else if !current.isEmpty {
                out.append((word: current, lemma: nil))
                current = ""
            }
        }
        if !current.isEmpty { out.append((word: current, lemma: nil)) }
        return out
    }
}
