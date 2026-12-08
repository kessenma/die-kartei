//
//  GameShortfallSheet.swift
//  german-ai-flashcards
//
//  What happens when the source the learner picked doesn't have enough playable words.
//
//  It offers to top up rather than refusing: a deck of eight cards is a perfectly good start for a
//  word search, it just needs a few more words to hide. Borrowed words are marked in the pool so
//  the round's summary can say where they came from — the learner should never be told they
//  practised their own deck when half the grid came from a Goethe list.
//
//  Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews): the
//  owner reads its own decks and hands in the source's words and the decks that could join; the
//  top-up itself is `GameSources` (DieKarteiCore).
//

import SwiftUI

struct GameShortfallSheet: View {
    let kind: SpielKind
    let row: GameSourceSummary
    /// The source's own words, as the owner resolved them.
    let base: GameWordPool
    /// Decks other than the one that fell short, that have something to contribute.
    let otherDecks: [GameTopUpDeck]
    /// Popper's and Runner's limits, which change with the mode (nil: the kind's own).
    var requirementsOverride: GameWordRequirements? = nil
    /// Called with a topped-up pool that is ready to play.
    let onStart: (GameWordPool) -> Void

    @Environment(\.dismiss) var dismiss
    @Environment(\.appTheme) var appTheme

    private var requirements: GameWordRequirements { requirementsOverride ?? kind.requirements }

    private var needed: Int {
        max(0, requirements.wordCount.lowerBound - row.usableCount)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(row.title).font(.subheadline).fontWeight(.semibold)
                        Text("\(row.usableCount) playable \(row.usableCount == 1 ? "word" : "words") · \(kind.germanTitle) needs \(requirements.wordCount.lowerBound)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(requirements.blurb)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                } header: {
                    Text("Zu wenige Wörter · Not enough words").themedSectionHeader()
                }
                .themedListRow()

                Section {
                    ForEach(GoetheLevel.allCases) { level in
                        Button {
                            topUp(from: level)
                        } label: {
                            SourcePickerRow(
                                title: "Aus Goethe \(level.rawValue)",
                                subtitle: "Add \(needed) \(needed == 1 ? "word" : "words") from \(level.examName)",
                                icon: "text.book.closed"
                            )
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("Auffüllen · Top up").themedSectionHeader()
                } footer: {
                    Text("Borrowed words are marked in the round's summary, so you can tell them from your own.")
                        .font(.caption2)
                }
                .themedListRow()

                if otherDecks.count > 0 {
                    Section {
                        ForEach(otherDecks) { deck in
                            Button {
                                topUp(with: deck)
                            } label: {
                                SourcePickerRow(title: deck.topic,
                                                subtitle: "Play both decks together",
                                                icon: "square.stack.3d.up")
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        Text("Mit einem Stapel · With another deck").themedSectionHeader()
                    }
                    .themedListRow()
                }
            }
            .themedListScreen()
            .navigationTitle(kind.germanTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
            }
        }
    }

    // MARK: - Top-up

    private func topUp(from level: GoetheLevel) {
        finish(GameSources.toppedUp(base, from: level, needed: needed, requirements: requirements))
    }

    private func topUp(with deck: GameTopUpDeck) {
        finish(GameSources.toppedUp(base, with: deck))
    }

    private func finish(_ pool: GameWordPool) {
        dismiss()
        // Let the sheet finish dismissing before the player covers the screen — the same ordering
        // `ActivityCategoryView` uses for the document-deck sheet.
        DispatchQueue.main.async { onStart(pool) }
    }
}
