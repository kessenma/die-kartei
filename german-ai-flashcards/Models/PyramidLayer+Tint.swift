//
//  PyramidLayer+Tint.swift
//  german-ai-flashcards
//
//  A pyramid layer's colour, apart from the layer itself (PyramidLayer.swift is Foundation-only
//  and shared with Android through DieKarteiCore). Both apps compile this file.
//

import SwiftUI

extension PyramidLayerID {
    /// Follows the app's activity color language (matching the category tiles and the streak
    /// calendar's timeline), so a layer reads the same wherever it appears.
    var tint: Color {
        switch self {
        case .fundament:      .orange
        case .wortschatzA1:   .blue
        case .geschichtenA1:  .pink
        case .grammatikKern:  .purple
        case .vertiefungA2:   .indigo
        case .spitze:         .green
        }
    }
}
