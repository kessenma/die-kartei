//
//  Achievement+Tint.swift
//  german-ai-flashcards
//
//  A badge's colour, apart from the badge itself (Achievement.swift is Foundation-only and shared
//  with Android through DieKarteiCore). Both apps compile this file.
//

import SwiftUI

extension AchievementAccent {
    var color: Color {
        switch self {
        case .blue:   .blue
        case .orange: .orange
        case .yellow: .yellow
        case .indigo: .indigo
        case .purple: .purple
        case .green:  .green
        case .pink:   .pink
        }
    }
}

extension Achievement {
    var accent: Color { accentName.color }
}
