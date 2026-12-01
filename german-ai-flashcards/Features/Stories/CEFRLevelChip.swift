import SwiftUI

// Shared with the Android app (DieKarteiAndroid/shared_views.txt). Moved out of StoryListView.swift.

// MARK: - Level chip

extension CEFRLevel {
    /// The level's capsule color, shared by `CEFRLevelChip` and the list's level filter pills.
    var chipColor: Color {
        switch self {
        case .a1: .green
        case .a2: .teal
        case .b1: .blue
        case .b2: .indigo
        case .c1: .orange
        }
    }
}

/// Small colored capsule showing a CEFR level, shared by the story rows and detail header.
struct CEFRLevelChip: View {
    let level: CEFRLevel

    @Environment(\.appTheme) var appTheme

    var body: some View {
        Text(level.rawValue)
            .font(.caption.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(level.chipColor, in: appTheme.pillShape)
    }
}
