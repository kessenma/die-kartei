//
//  KasusHistoryRows+Platform.swift
//  german-ai-flashcards
//
//  The iOS half of the shared history rows (KasusHistoryRows.swift, KasusRoundDetailView.swift):
//  a tutor-written story's title comes from the SwiftData store, and the previews, which need it.
//  Android's file of the same name answers nil (no tutor-written Kasus stories there yet).
//

import SwiftUI
import SwiftData

extension KasusRoundRow {
    func generatedStoryTitle(_ id: String) -> String? { KasusStoryStore.title(id: id, in: modelContext) }
}

extension KasusRoundDetailView {
    func generatedStoryTitle(_ id: String) -> String? { KasusStoryStore.title(id: id, in: modelContext) }
}

// MARK: - Previews

#Preview("Round detail · 4 themes") {
    let container = KasusHistoryPreview.container()
    let round = try! container.mainContext.fetch(
        FetchDescriptor<KasusRound>(sortBy: [SortDescriptor(\.date, order: .reverse)])
    ).first!
    return TabView {
        ForEach(AppTheme.allCases) { theme in
            NavigationStack {
                KasusRoundDetailView(round: round)
            }
            .environment(\.appTheme, theme)
            .tabItem { Text(theme.label) }
        }
    }
    .modelContainer(container)
}

#Preview("Round detail · counts only") {
    let round = KasusRound(storyID: "quick-dativ", unitRaw: KasusUnit.dativ.rawValue,
                           stepRaw: KasusRoundStep.quick.rawValue, askedCount: 10, firstTryCount: 6,
                           durationSeconds: 95,
                           perCase: [.nominativ: .init(asked: 2, firstTry: 2), .akkusativ: .init(asked: 3, firstTry: 2),
                                     .dativ: .init(asked: 5, firstTry: 2)])
    return NavigationStack {
        KasusRoundDetailView(round: round)
    }
    .inMemoryModelContainer(for: [KasusRound.self])
}
