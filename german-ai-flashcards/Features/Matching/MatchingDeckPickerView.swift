//
//  MatchingDeckPickerView.swift
//  german-ai-flashcards
//
//  Pushed from the Home ▸ Vocabulary "Card Matching" tile. Lists the decks worth a matching
//  round — bundled Goethe levels (always available) plus the learner's own saved decks with
//  enough pairs — and launches the immersive `.matching` game through the shared `ActivityRouter`.
//  Round size + tricky-pair repetition come from Settings ▸ Cards ▸ Card Matching; the progress
//  section on top reads the persisted `MatchingRound` / `MatchingPairStat` history. The sections
//  are shared with the Android app (MatchingPickerSections.swift).
//

import SwiftUI
import SwiftData

struct MatchingDeckPickerView: View {
    var modelManager: MLXModelManager

    @Query(sort: \SavedDeck.createdAt, order: .reverse) private var decks: [SavedDeck]
    @Query(sort: \MatchingRound.date, order: .reverse) private var rounds: [MatchingRound]
    @Query private var pairStats: [MatchingPairStat]
    @Environment(ActivityRouter.self) private var router
    @Environment(\.modelContext) private var modelContext

    private var deckStore: DeckStore { DeckStore(modelContext: modelContext) }

    private var playableDecks: [SavedDeck] {
        decks.filter { $0.isBrowsableContent && $0.cards.count >= MatchingSession.minPairs }
    }

    private var trickyCount: Int { pairStats.filter(\.isTricky).count }

    var body: some View {
        List {
            if !rounds.isEmpty {
                MatchingProgressSection(rounds: rounds.count, accuracy: MatchingRoundRules.recentAccuracy(rounds),
                                        trickyCount: trickyCount)
            }
            MatchingGoetheSection { level in
                router.launch(.matching(deckStore.goetheMatchingSession(
                    level: level,
                    maxPairs: modelManager.matchingPairCount,
                    trickyFirst: modelManager.matchingTrickyFirst
                )))
            }

            if !playableDecks.isEmpty {
                MatchingDecksSection(decks: playableDecks.map {
                    MatchingDeckChoice(id: $0.id, topic: $0.topic, cardCount: $0.cards.count)
                }) { choice in
                    guard let deck = playableDecks.first(where: { $0.id == choice.id }) else { return }
                    router.launch(.matching(deckStore.matchingSession(
                        from: deck,
                        maxPairs: modelManager.matchingPairCount,
                        trickyFirst: modelManager.matchingTrickyFirst
                    )))
                }
            }
        }
        .themedListScreen()
        .biNavigationTitle("Karten-Paare", "Card matching")
        .navigationBarTitleDisplayMode(.inline)
    }
}
