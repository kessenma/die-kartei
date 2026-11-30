//
//  CEFRLevel+Story.swift
//  german-ai-flashcards
//
//  Per-level story shape: length, prompt constraints and token budget, apart from the SwiftData
//  story model in StudyStory.swift, so the Kasus validator's length check compiles on Android
//  too (DieKarteiCore).
//

import Foundation

extension CEFRLevel {
    /// The level below, or A1 itself. Leicht lesen writes at this.
    nonisolated var oneBelow: CEFRLevel {
        switch self {
        case .a1, .a2: .a1
        case .b1: .a2
        case .b2: .b1
        case .c1: .b2
        }
    }

    /// The level above, or C1 itself. Leicht lesen takes its length from it.
    nonisolated var oneAbove: CEFRLevel {
        switch self {
        case .a1: .a2
        case .a2: .b1
        case .b1: .b2
        case .b2, .c1: .c1
        }
    }

    /// Target story length in words — roughly the reading-text lengths of the level's exam.
    var storyWordRange: ClosedRange<Int> {
        switch self {
        case .a1: 80...120
        case .a2: 120...180
        case .b1: 200...280
        case .b2: 300...400
        case .c1: 400...550
        }
    }

    /// Hard constraints injected into the story prompt. The CEFR label alone doesn't hold a
    /// small model at level; tense whitelists and sentence caps do.
    var storyConstraints: String {
        switch self {
        case .a1:
            "Benutze NUR Präsens. Nur Hauptsätze, maximal 8 Wörter pro Satz. Benutze nur sehr häufige, einfache Wörter."
        case .a2:
            "Benutze Präsens und Perfekt. Kurze Sätze (maximal 12 Wörter); Nebensätze mit weil/dass sind erlaubt. Einfacher Alltagswortschatz."
        case .b1:
            "Benutze Präsens, Perfekt und Präteritum für die Erzählung. Alltagswortschatz und klare Satzstrukturen."
        case .b2:
            "Natürliches Deutsch mit abwechslungsreichen Satzstrukturen; Konjunktiv II und Meinungen sind willkommen."
        case .c1:
            "Natürliche, idiomatische Prosa mit komplexen Strukturen, Nuancen und impliziter Bedeutung."
        }
    }

    /// Output budget for the story call, sized to `storyWordRange` plus format overhead.
    var storyMaxTokens: Int {
        switch self {
        case .a1: 400
        case .a2: 550
        case .b1: 800
        case .b2: 1100
        case .c1: 1400
        }
    }
}
