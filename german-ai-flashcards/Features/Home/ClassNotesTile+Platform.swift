//
//  ClassNotesTile+Platform.swift
//  german-ai-flashcards
//
//  iOS's previews of the shared Deutschkurs tile (ClassNotesTile.swift), beside the iOS-only tiles.
//

import SwiftUI

// MARK: - Previews

@MainActor
private func classNotesTilePreview(_ theme: AppTheme) -> some View {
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
        }
        .padding(20)
    }
    .themedScreen()
    .environment(\.appTheme, theme)
}

#Preview("Class notes tile · System")   { classNotesTilePreview(.klar) }
#Preview("Class notes tile · Soft")     { classNotesTilePreview(.sanft) }
#Preview("Class notes tile · Notebook") { classNotesTilePreview(.kritzel) }
#Preview("Class notes tile · Bauhaus")  { classNotesTilePreview(.grundform) }
#Preview("Class notes tile · Bauhaus dark") { classNotesTilePreview(.grundform).preferredColorScheme(.dark) }
