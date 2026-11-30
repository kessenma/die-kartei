//
//  PrepositionDrill.swift
//  german-ai-flashcards
//
//  The Präpositionen hub's two tracks and its Kasus drill sources, as values both apps' hubs
//  launch from (`PrepositionHubSections.swift`). Foundation only (DieKarteiCore).
//

import Foundation

/// Which track the hub shows (remembered under `prepositions.track`).
enum PrepositionTrack: String, CaseIterable, Identifiable {
    case ort, verb
    var id: String { rawValue }
    var label: String {
        switch self {
        case .ort:  "Ort & Zeit"
        case .verb: "Verb + Präposition"
        }
    }
}

/// A Kasus drill source on the Ort & Zeit track. Deliberately no single-case rounds: a round of
/// nothing but Dativ prepositions has the same answer every time, so every source mixes at least
/// two groups.
enum PrepositionDrill: CaseIterable {
    case all, akkusativOrDativ, fixedOrTwoWay

    /// The row's title.
    var title: String {
        switch self {
        case .all: "All Prepositions"
        case .akkusativOrDativ: "Akkusativ or Dativ?"
        case .fixedOrTwoWay: "Fixed or Two-Way?"
        }
    }

    /// The round's source label (the game's top bar, and the round history's topic).
    var topic: String {
        switch self {
        case .all: "All Prepositions"
        case .akkusativOrDativ: "Akkusativ or Dativ"
        case .fixedOrTwoWay: "Fixed or Two-Way"
        }
    }

    /// The groups the round draws from, and the buttons it offers.
    var groups: Set<PrepositionCase> {
        switch self {
        case .all: Set(PrepositionCase.allCases)
        case .akkusativOrDativ: [.akkusativ, .dativ]
        case .fixedOrTwoWay: [.akkusativ, .dativ, .wechsel]
        }
    }

    /// The tricky round: the ones the learner keeps missing, with all four buttons (a tricky
    /// pool can hold anything, and narrowing them would hand over half the answer).
    static let trickyTopic = "Tricky Prepositions"
}
