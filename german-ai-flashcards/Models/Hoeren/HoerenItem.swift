//
//  HoerenItem.swift
//  german-ai-flashcards
//
//  The Hören room's value types: which room a round is from, how it plays, and one item of a
//  round. Foundation only, so Android's DieKarteiCore compiles them too; the SwiftData round that
//  stores them is `HoerenRound`.
//

import Foundation

nonisolated enum HoerenRoundKind: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case zahlen
    case diktat
    case gist
    /// Lautpaare · Sound pairs: hear one word, pick which of two. Builds before it read the kind
    /// as unknown (a plain „Hören“ row, no stats), so the rounds sync without breaking them.
    case lautpaare

    var id: String { rawValue }

    var germanLabel: String {
        switch self {
        case .zahlen: "Zahlen-Diktat"
        case .diktat: "Diktat"
        case .gist:   "Worum geht's?"
        case .lautpaare: "Lautpaare"
        }
    }

    var englishLabel: String {
        switch self {
        case .zahlen: "Numbers, heard once"
        case .diktat: "Write what you hear"
        case .gist:   "The gist in your own words"
        case .lautpaare: "Sound pairs"
        }
    }

    var systemImage: String {
        switch self {
        case .zahlen: "number.circle"
        case .diktat: "text.cursor"
        case .gist:   "text.bubble"
        case .lautpaare: "ear"
        }
    }
}

/// Study mode lets the learner pause, replay and slow down (all counted). Single pass plays once.
nonisolated enum HoerenPlayback: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case singlePass
    case study

    var id: String { rawValue }

    var label: String {
        switch self {
        case .singlePass: "Single pass"
        case .study:      "Study mode"
        }
    }

    var detail: String {
        switch self {
        case .singlePass: "Heard once, as in the DLI test. A replay is allowed and counted."
        case .study:      "Replay and slow down as often as you like. Each one is counted."
        }
    }
}

/// One item of a round. Fields that belong to one kind are optional, so a round of any kind
/// decodes the same way and older rounds survive new fields.
nonisolated struct HoerenItem: Codable, Hashable, Sendable, Identifiable {
    var id: Int
    /// The expected answer as shown: a number's written form, the dictated sentence, a story title.
    var expected: String
    /// What the voice read.
    var spoken: String
    /// What the learner typed.
    var typed: String = ""
    var correct: Bool = false
    var replays: Int = 0
    var slow: Bool = false

    // Zahlen-Diktat
    var numberKindRaw: String? = nil
    var numberValue: HoerenNumberValue? = nil
    var typedValue: HoerenNumberValue? = nil
    var confusionRaw: String? = nil

    // Diktat
    var diktat: DiktatResult? = nil
    var sentenceSourceRaw: String? = nil
    var headword: String? = nil
    var headwordEnglish: String? = nil
    /// The second try after the reveal ("Nochmal schreiben"), written with the answer in view.
    /// Practice only: the first attempt (`typed`, `diktat`) stays the score. Nil when skipped.
    var corrected: String? = nil
    /// The voice that read it (an identifier of the device's voices), when Diktat's options chose
    /// one. Nil: the app's voice.
    var voice: String? = nil
    /// Written in ink that stays and checked by the learner word by word (nothing reads ink).
    /// `typed` is empty then. Nil: typed or Scribbled, checked by the app.
    var selfChecked: Bool? = nil
    /// The second try was written in ink (nothing to compare, so `corrected` stays nil).
    var secondInk: Bool? = nil
    /// The learner's own ✓ (true) or ✗ (false) for the whole item, in the Diktat table
    /// (`DiktatTableRound`): always for a row written in ink, and for a typed row only when they
    /// changed the app's mark. `correct` follows it. Nil: the app's mark stands.
    var selfMarked: Bool? = nil
    /// Verstanden? (`ReadAloudCheck`): the sentence read aloud after the reveal, and how many of
    /// its words the recognizer understood. Practice only: never the score, the schedule or the
    /// coach. Nil: not read aloud (left out of the stored JSON, so no codec change).
    var readAloud: ReadAloudRecord? = nil

    // Worum geht's?
    var predictions: [String]? = nil
    var predictionHits: [String]? = nil
    var summary: String? = nil
    var keyPoints: [String]? = nil
    /// Per key point: 0 nein, 1 teilweise, 2 ja (self-checked).
    var selfTicks: [Int]? = nil
    var revealedEarly: Bool? = nil

    // Lautpaare (`expected` is the word that played, `typed` the one picked, `voice` the voice)
    /// The pair's id in `lautpaare.json`.
    var soundPair: String? = nil
    /// The pair's contrast („u-ue“, „lang-kurz“…), so the stats survive a pair being dropped.
    var soundContrast: String? = nil

    var numberKind: HoerenNumberKind? { numberKindRaw.flatMap(HoerenNumberKind.init(rawValue:)) }
    var confusion: HoerenConfusion? { confusionRaw.flatMap(HoerenConfusion.init(rawValue:)) }
    /// Heard on the first play, with no replay.
    var firstPass: Bool { correct && replays == 0 }
}
