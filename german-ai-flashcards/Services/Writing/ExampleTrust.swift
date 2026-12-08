//
//  ExampleTrust.swift
//  german-ai-flashcards
//
//  Whether a card's example sentence may be a scored Lückentext. A card stores one example and no
//  record of where it came from (`SavedCard.exampleSentence`), so trust is read from the deck's
//  kind plus the bundled lists, never from a new synced field. Pure and shared with Android
//  (DieKarteiCore). docs/WRITING_RECALL.md ▸ Which examples count.
//
//  - trusted: Goethe A1/A2 examples (cleaned, docs/VOCAB_EXAMPLES.md), Tatoeba Perfekt sentences
//    (`exampleSource == "tatoeba"`), the authored verb + preposition examples; and any card in any
//    deck whose example is word for word the bundled one for that word.
//  - teacher: document, class and job-ad decks: sentences the learner's teacher or a real job ad
//    printed.
//  - ungeprüft: model-written or mixed sources: AI decks, story decks (AI stories), conversation
//    decks (chats), the Phrasen deck (saved from chats and stories), paper decks, song decks
//    (lyrics: spoken forms, community-typed), the older
//    hand-made past-tense examples. Shown as a self-check gap with an "ungeprüft" label, never
//    scored as wrong.
//

import Foundation

nonisolated enum ExampleTrust: String, Codable, Hashable, Sendable, CaseIterable {
    case trusted
    case teacher
    case ungeprueft

    /// A typed answer in this sentence may be called wrong. Ungeprüft sentences only say what the
    /// card's word was, and leave the rating to the learner.
    var isScored: Bool { self != .ungeprueft }

    /// The small label beside the sentence.
    var label: String {
        switch self {
        case .trusted: BilingualLabel.text("Geprüft · Checked")
        case .teacher: BilingualLabel.text("Aus dem Kurs · From your material")
        case .ungeprueft: "ungeprüft · unchecked"
        }
    }

    /// Where a bundled example came from, when a card's sentence is word for word one of them.
    enum Bundled: String, Sendable {
        case goethe, tatoeba, verbPreposition, olderPastTense
    }

    /// The trust of a card's example. `bundled` is what `bundledSource` found for this card's word
    /// and sentence: a bundled match wins over the deck's kind.
    static func level(deckKind: DeckKind, bundled: Bundled? = nil) -> ExampleTrust {
        switch bundled {
        case .goethe, .tatoeba, .verbPreposition: return .trusted
        case .olderPastTense: return .ungeprueft
        case nil: break
        }
        switch deckKind {
        case .goethe, .goetheSRS, .verbPrepositionSRS:
            return .trusted
        case .document, .classNotes, .job:
            return .teacher
        case .pastTense, .pastTenseSRS:
            // Only the Tatoeba sentences are checked; those are found through `bundled`.
            return .ungeprueft
        case .generated, .story, .conversation, .phrase, .paper, .grammar:
            return .ungeprueft
        case .song:
            // Real German, but sung: „hab'“, dropped endings and word order bent to the rhyme, from
            // lyrics a library's listeners typed. A gap to check yourself, never scored.
            return .ungeprueft
        }
    }

    /// A card's example trust, as both players work it out: no example is ungeprüft; otherwise its
    /// own deck's kind (nil: a session with no saved deck, counted as generated), lifted by a
    /// bundled match.
    @MainActor
    static func of(example: String?, german: String, deckKind: DeckKind?) -> ExampleTrust {
        guard let example, !example.isEmpty else { return .ungeprueft }
        return level(deckKind: deckKind ?? .generated, bundled: bundledSource(german: german, example: example))
    }

    /// Whether `example` is, word for word, the bundled example for `german`: a Goethe headword's,
    /// a past-tense verb's (Tatoeba or older), or a verb + preposition pair's.
    @MainActor
    static func bundledSource(german: String, example: String) -> Bundled? {
        let sentence = key(example)
        guard !sentence.isEmpty else { return nil }
        let split = CardKind.split(german)
        if let goethe = GoetheVocabService.index[split.word], let bundled = goethe.example, key(bundled) == sentence {
            return .goethe
        }
        if let verb = PastTenseVerbService.allEntries.first(where: { $0.infinitive == split.word }),
           let bundled = verb.example, key(bundled) == sentence {
            return verb.exampleSource == "tatoeba" ? .tatoeba : .olderPastTense
        }
        if VerbPrepositionService.all().contains(where: { pair in pair.examples.contains { key($0.german) == sentence } }) {
            return .verbPreposition
        }
        return nil
    }

    private static func key(_ s: String) -> String {
        WrittenAnswerCheck.normalize(s)
    }
}
