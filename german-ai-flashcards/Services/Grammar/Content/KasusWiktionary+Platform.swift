//
//  KasusWiktionary+Platform.swift
//  german-ai-flashcards
//
//  The Wiktionary lookups the Kasus lexicon (`AppKasusLexicon`) asks, per platform. iOS: the
//  bundled database through `WiktionaryValidator` (SQLite). The Android app's core has its own
//  (DieKarteiCore/Sources/DieKarteiCore/Platform/KasusWiktionary+Android.swift).
//

import Foundation

enum KasusWiktionary {
    /// A noun's gender, when every Wiktionary noun entry agrees. Nil when it doesn't know it.
    static func nounGender(of lemma: String) -> Gender? {
        WiktionaryValidator.shared.nounArticle(for: lemma)?.article.gender
    }

    /// The parts of speech Wiktionary files the word under. Nil without a dictionary.
    static func partsOfSpeech(of word: String) -> Set<String>? {
        WiktionaryValidator.shared.partsOfSpeech(of: word)
    }
}
