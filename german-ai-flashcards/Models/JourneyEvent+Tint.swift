//
//  JourneyEvent+Tint.swift
//  german-ai-flashcards
//
//  A Dein Weg row's colour: the core names it (`JourneyTint`), SwiftUI draws it. Shared with the
//  Android app (linked into its SharedViews).
//

import SwiftUI

extension JourneyTint {
    var color: Color {
        switch self {
        case .orange: .orange
        case .blue:   .blue
        case .green:  .green
        case .pink:   .pink
        case .indigo: .indigo
        case .teal:   .teal
        case .achievement(let accent): accent.color
        case .rank(let rank): rank.tint
        }
    }
}

extension JourneyEvent {
    var tint: Color { tintName.color }
}
