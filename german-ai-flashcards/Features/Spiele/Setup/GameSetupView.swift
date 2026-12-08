//
//  GameSetupView.swift
//  german-ai-flashcards
//
//  The one setup screen all three Spiele share: pick where the words come from, set the game's own
//  options, start. Each game wraps this with ~80 lines of its own toggles rather than keeping a
//  third near-copy of `ArticleGameSetupView`.
//
//  The round is composed *here*, before the game is launched, so the player never has an error
//  state: by the time the full-screen cover appears, the words are chosen and (for the grid games)
//  the puzzle is built. "Not enough words" is a question answered on the one screen that can
//  actually do something about it.
//
//  The rows are `GameSourceSection` (GameSetupSections.swift) and the round's words come from
//  `GameSources`, both shared with the Android app, whose `GameSetupView` reads its own decks.
//

import SwiftUI
import SwiftData

struct GameSetupView<Options: View>: View {
    let kind: SpielKind
    /// Popper's and Runner's limits, which change with the mode and the pictures-only switch
    /// (nil: the kind's own).
    var requirementsOverride: GameWordRequirements? = nil
    /// The game's own toggles, shown in their own section.
    @ViewBuilder var options: () -> Options
    /// The single launch funnel. Called with a pool already fitted to this game's limits.
    let start: (GameWordPool) -> Void

    @Query(sort: \SavedDeck.createdAt, order: .reverse) private var decks: [SavedDeck]
    @Query(sort: \ClassCourse.name) private var courses: [ClassCourse]
    @Environment(\.appTheme) private var appTheme

    /// Resolved off the render path: deck decoding and the merged Goethe index are both too slow
    /// for a view body, the same reason `ArticleGameSetupView` holds its pools in `@State`.
    @State private var summaries: [GameSourceSummary] = []
    @State private var resolved = false
    /// The source the learner tapped that didn't have enough words.
    @State private var shortfall: GameSourceSummary?
    @State private var errorMessage: String?

    private var requirements: GameWordRequirements { requirementsOverride ?? kind.requirements }

    private var goetheRows: [GameSourceSummary] { summaries.filter(\.isGoethe) }
    private var deckRows: [GameSourceSummary] { summaries.filter(\.isDeck) }
    private var courseRows: [GameSourceSummary] { summaries.filter(\.isCourse) }

    var body: some View {
        List {
            Section {
                options()
            } header: {
                Text("Einstellungen · Options").themedSectionHeader()
            }
            .themedListRow()

            GameSourceSection(rows: goetheRows, header: "Goethe · Wortlisten",
                              footer: "Works before you have built a single deck.", choose: choose)

            if !deckRows.isEmpty {
                GameSourceSection(rows: deckRows, header: "Deine Stapel · Your decks", choose: choose)
            }
            if !courseRows.isEmpty {
                GameSourceSection(rows: courseRows, header: "Deutschkurs", choose: choose)
            }

            if !resolved {
                Section {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Wörter zählen …").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .themedListRow()
            }

            if let errorMessage {
                Section {
                    Text(errorMessage).font(.footnote).foregroundStyle(.secondary)
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        .navigationTitle(kind.germanTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: requirements) {
            // `summaries` is rebuilt on every appearance: a deck may have gained cards since.
            summaries = GameWordResolver.summaries(decks: decks, courses: courses,
                                                   requirements: requirements)
            resolved = true
        }
        .sheet(item: $shortfall) { row in
            GameShortfallSheet(
                kind: kind, row: row,
                base: GameWordResolver.pool(for: row.source, decks: decks, courses: courses),
                otherDecks: GameWordResolver.topUpDecks(for: row, decks: decks),
                requirementsOverride: requirementsOverride
            ) { pool in
                launch(pool)
            }
        }
    }

    // MARK: - Starting a round

    private func choose(_ row: GameSourceSummary) {
        guard row.isEnough else {
            // Not enough words: hand it to the sheet that can offer a top-up, rather than
            // refusing with a message the learner can't act on.
            shortfall = row
            return
        }
        let pool = GameWordResolver.pool(for: row.source, decks: decks, courses: courses)
        launch(pool)
    }

    private func launch(_ pool: GameWordPool) {
        guard let words = GameSources.roundWords(pool, kind: kind, requirements: requirements) else {
            errorMessage = "Those words wouldn't make a round. \(requirements.blurb)"
            return
        }
        var round = pool
        round.words = words
        errorMessage = nil
        start(round)
    }
}
