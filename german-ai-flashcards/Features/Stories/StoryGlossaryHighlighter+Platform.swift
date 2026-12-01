//
//  StoryGlossaryHighlighter+Platform.swift
//  german-ai-flashcards
//
//  iOS's words and lemmas for the shared glossary matcher (StoryGlossaryHighlighter.swift):
//  NLTagger, as the matcher always used. Android's half is DieKarteiCore's
//  Platform/StoryWordLemmas+Android.swift.
//

import Foundation
import NaturalLanguage

enum StoryWordLemmas {
    /// The text's words in order (no punctuation or spaces), each with NLTagger's lemma if it
    /// has one.
    static func words(in text: String) -> [(word: String, lemma: String?)] {
        var out: [(word: String, lemma: String?)] = []
        let tagger = NLTagger(tagSchemes: [.lemma])
        tagger.string = text
        tagger.setLanguage(.german, range: text.startIndex..<text.endIndex)
        tagger.enumerateTags(
            in: text.startIndex..<text.endIndex,
            unit: .word,
            scheme: .lemma,
            options: [.omitPunctuation, .omitWhitespace, .omitOther]
        ) { tag, range in
            out.append((word: String(text[range]), lemma: tag?.rawValue))
            return true
        }
        return out
    }
}
