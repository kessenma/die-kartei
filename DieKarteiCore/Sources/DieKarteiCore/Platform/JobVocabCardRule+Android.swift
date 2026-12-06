//
//  JobVocabCardRule+Android.swift
//  DieKarteiCore (Android only; iOS's half is JobVocabDeck+Platform.swift)
//
//  Whether a picked word makes a card: iOS's document-deck rule (`DocumentDeckService.makesCard`)
//  without its language recognizer. German, English with a letter, no umlaut or ß outside
//  brackets (German on the English side), and not the German again with no article to teach.
//  What Android can't tell: an English side of three or more German words with no umlaut.
//

import Foundation

enum JobVocabCardRule {
    static func makesCard(german: String, english: String) -> Bool {
        let english = english.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !german.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              english.contains(where: { $0.isLetter }) else { return false }
        var outside = ""
        var depth = 0
        for c in english {
            if c == "(" { depth += 1; continue }
            if c == ")" { depth = max(0, depth - 1); continue }
            if depth == 0 { outside.append(c) }
        }
        if outside.contains(where: { "äöüßÄÖÜ".contains($0) }) { return false }
        guard CardKind.split(german).article == nil else { return true }
        func letters(_ text: String) -> String { String(text.lowercased().filter { $0.isLetter || $0.isNumber }) }
        return letters(german) != letters(english)
    }
}
