//
//  GrammarProgressPane.swift
//  german-ai-flashcards
//
//  Grammatik ▸ Fortschritt: what the grammar rounds add up to. Four sections, all derived —
//  nothing here is stored.
//
//    Grammatik-Tage        13 weeks of grammar days, shaded by time (`GrammarDayStrip`)
//    Zeit pro Übung        one row per exercise: time, rounds, right first try
//    Pro Fall              rounds · answers · first-try share, one bar per case
//    Verlauf               the drill-down into the rounds themselves
//
//  The sections themselves are shared with Android (GrammarProgressSections.swift).
//
//  A `Group` of `Section`s rather than its own `List`, so it drops into the hub's list the way
//  `StreakCalendarSection` drops into Home's. It owns its three `@Query`s on purpose: SwiftUI
//  doesn't build a child's queries until the child enters the tree, so the hub's Üben mode pays
//  nothing for them.
//
//  The numbers come from the rounds, not from `StudyDay` — see `GrammarProgress` for why, and
//  for the consequence the footer states out loud.
//

import SwiftUI
import SwiftData

struct GrammarProgressPane: View {
    /// Unsorted: the aggregation reads every round and doesn't care about order.
    @Query private var kasusRounds: [KasusRound]
    @Query private var articleRounds: [ArticleRound]
    @Query private var prepositionRounds: [PrepositionRound]

    /// How far back the day strip looks. Thirteen weeks is a quarter, and the width the strip
    /// fits without scrolling on a phone.
    private static let weeks = 13

    var body: some View {
        let progress = GrammarProgress(kasus: kasusRounds, articles: articleRounds,
                                       prepositions: prepositionRounds)
        Group {
            if progress.rounds == 0 {
                GrammarProgressEmptySection()
            } else {
                GrammarDaysSection(progress: progress, weeks: Self.weeks)
                GrammarExercisesSection(progress: progress)
                GrammarCaseSection(progress: progress)
            }
            GrammarHistoryRowSection(latest: latest)
        }
    }

    /// The newest listed round of any kind, for the Verlauf row.
    private var latest: GrammarLastRound? {
        GrammarHistoryEntry.all(kasus: kasusRounds, articles: articleRounds, prepositions: prepositionRounds)
            .first.map { GrammarLastRound(shortLabel: $0.shortLabel, firstTry: $0.firstTry, asked: $0.asked, date: $0.date) }
    }
}

// MARK: - Preview

#Preview("Fortschritt · 4 themes") {
    TabView {
        ForEach(AppTheme.allCases) { theme in
            NavigationStack {
                List {
                    GrammarProgressPane()
                }
                .themedListScreen()
                .biNavigationTitle("Grammatik · Grammar")
                .navigationBarTitleDisplayMode(.inline)
            }
            .environment(\.appTheme, theme)
            .tabItem { Text(theme.label) }
        }
    }
    .modelContainer(KasusHistoryPreview.container())
}
