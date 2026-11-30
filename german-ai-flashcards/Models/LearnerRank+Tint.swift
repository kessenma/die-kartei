//
//  LearnerRank+Tint.swift
//  german-ai-flashcards
//
//  The rank's accent colour, apart from the rank itself (LearnerLevel.swift is Foundation-only
//  and shared with Android through DieKarteiCore). Both apps compile this file.
//

import SwiftUI

extension LearnerRank {
    /// Accent per rank, so climbing visibly changes the level card. Follows the app's existing
    /// activity color language (blue/purple/green family), ending in a gold for the top ranks.
    var tint: Color {
        switch self {
        case .neuling:      .blue
        case .anfaenger:    .teal
        case .lernender:    .green
        case .entdecker:    .purple
        case .kenner:       .indigo
        case .sprachfreund: .pink
        case .wortschmied:  .orange
        case .meister:      Color(light: 0xB8860B, dark: 0xE6C15A)   // gold
        case .grossmeister: Color(light: 0x8B6508, dark: 0xF0D77B)   // deep gold
        }
    }
}
