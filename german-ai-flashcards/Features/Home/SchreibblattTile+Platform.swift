//
//  SchreibblattTile+Platform.swift
//  german-ai-flashcards
//
//  iOS's half of the Schreibblatt tile (SchreibblattTile.swift, shared with Android): its
//  previews, which show it under the iOS-only Job prep and Deutschkurs tiles.
//

import SwiftUI

// MARK: - Previews

@MainActor
private func schreibblattTilePreview(_ theme: AppTheme) -> some View {
    ScrollView {
        VStack(spacing: 14) {
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)],
                spacing: 14
            ) {
                ForEach(ActivityCategory.allCases) { ActivityCategoryTile(category: $0) }
            }
            JobPrepTile()
            ClassNotesTile()
            SchreibblattTile()
        }
        .padding(20)
    }
    .themedScreen()
    .environment(\.appTheme, theme)
}

#Preview("Schreibblatt tile · System")   { schreibblattTilePreview(.klar) }
#Preview("Schreibblatt tile · Soft")     { schreibblattTilePreview(.sanft) }
#Preview("Schreibblatt tile · Notebook") { schreibblattTilePreview(.kritzel) }
#Preview("Schreibblatt tile · Bauhaus")  { schreibblattTilePreview(.grundform) }
#Preview("Schreibblatt tile · Bauhaus dark") { schreibblattTilePreview(.grundform).preferredColorScheme(.dark) }
