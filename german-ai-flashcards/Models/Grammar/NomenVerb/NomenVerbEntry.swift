//
//  NomenVerbEntry.swift
//  german-ai-flashcards
//
//  One noun + verb pair from the bundled list (`Resources/nomen_verb.json`): eine Entscheidung
//  treffen, zur Verfügung stellen. docs/NOMEN_VERB.md ▸ The lexicon. Foundation only, shared with
//  Android (DieKarteiCore), so both apps read the same pairs and grade them the same way.
//
//  Every field is a fact the pipeline found or a person checked (training/scripts/
//  nomen_verb_build.py, then the read): nothing here was decided by a model at run time.
//  Explanations are put together from these fields when shown, never stored.
//

import Foundation

nonisolated struct NomenVerbFile: Codable, Hashable {
    var version: Int
    var entries: [NomenVerbEntry]
}

nonisolated enum NomenVerbType: String, Codable, Hashable, CaseIterable {
    /// A pair whose verb doesn't follow from English (eine Entscheidung treffen).
    case kollokation
    /// A noun + light verb standing for a plain verb, often formal (zur Verfügung stellen).
    case funktionsverbgefuege
}

/// What else the pair takes beside its chunk: a preposition with its case (Rücksicht nehmen
/// *auf* + Akk.), or a bare person or thing in a case (*jemandem* Bescheid sagen).
nonisolated struct NomenVerbObject: Codable, Hashable {
    var prep: String? = nil
    /// „akk“ or „dat“.
    var `case`: String
}

/// The verb's principal parts, from Wiktionary: what lets „getroffen“ count as „treffen“.
nonisolated struct NomenVerbForms: Codable, Hashable {
    /// Third person singular present („trifft“; a separable verb as it stands: „schließt ab“).
    var thirdSingular: String
    /// First/third person singular Präteritum („traf“).
    var praeteritum: String
    /// Partizip II („getroffen“).
    var partizip: String
    /// „haben“ or „sein“.
    var auxiliary: String

    enum CodingKeys: String, CodingKey {
        case thirdSingular = "3sg", praeteritum = "prät", partizip = "part", auxiliary = "aux"
    }

    /// Every single word these forms are made of („schließt ab“ → schließt, ab).
    var words: [String] {
        [thirdSingular, praeteritum, partizip].flatMap { $0.split(separator: " ").map(String.init) }
    }
}

/// A real sentence showing the pair, retrieved (Tatoeba), never written.
nonisolated struct NomenVerbExample: Codable, Hashable {
    var text: String
    /// „tatoeba:<sentence id>“: where it came from, for attribution.
    var source: String
}

nonisolated struct NomenVerbEntry: Codable, Hashable, Identifiable {
    /// Stable: `entscheidung-treffen`, `zur-verfuegung-stellen`.
    var id: String
    /// The noun's lemma, singular („Entscheidung“, „Zahn“ for „sich die Zähne putzen“).
    var noun: String
    /// The noun's gender as an article: „der“, „die“, „das“.
    var genus: String
    /// The noun part as it is used: „eine Entscheidung“, „zur Verfügung“, „sich Gedanken“.
    var chunk: String
    /// The infinitive, without „sich“.
    var verb: String
    var reflexive: Bool
    var object: NomenVerbObject?
    /// „B1“ or „B2“.
    var level: String
    var type: NomenVerbType
    var english: String
    /// Verbs an English speaker reaches for that are wrong with this noun. Never correct.
    var traps: [String]
    /// Other verbs that are also right with this chunk. Never offered as wrong.
    var alternatives: [String]
    /// The plain verb the pair can stand for (Umformen): „entscheiden“. Nil when there is none.
    var plainVerb: String?
    var forms: NomenVerbForms
    var example: NomenVerbExample?
    /// How many Tatoeba sentences showed the pair when the list was built.
    var attested: Int

    /// The pair as a learner reads it: „eine Entscheidung treffen“, „sich Mühe geben“.
    var phrase: String { "\(chunk) \(verb)" }

    /// The preposition the chunk starts with („zur“, „in“), or nil for a plain noun chunk.
    var chunkPreposition: String? {
        let words = chunk.split(separator: " ").map(String.init).filter { $0 != "sich" }
        guard let first = words.first, words.count > 1, first.first?.isLowercase == true,
              NomenVerbEntry.chunkPrepositions.contains(first) else { return nil }
        return first
    }

    static let chunkPrepositions: Set<String> = ["zur", "zum", "in", "im", "ins", "unter", "aufs", "außer", "um", "zu", "auf"]
}
