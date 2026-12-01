import Foundation

// A real file in the core, not a link to the app: the Android half of iOS's
// Services/Grammar/Content/KasusWiktionary+Platform.swift (a different name, since one module can't
// hold two files of the same name). iOS asks the bundled Wiktionary database through SQLite, which
// the core can't import. The Android app doesn't ship that database yet (42 MB), so the Kasus
// lexicon works from the plural-only and dual-gender lists, the Goethe lists and the suffix rules,
// and the generated-story sentence checks that need a dictionary are skipped
// (`KasusLexicon.partsOfSpeech`).

enum KasusWiktionary {
    /// A noun's gender from Wiktionary. None on Android yet.
    static func nounGender(of lemma: String) -> Gender? { nil }

    /// The parts of speech Wiktionary files the word under. Nil: no dictionary.
    static func partsOfSpeech(of word: String) -> Set<String>? { nil }
}
