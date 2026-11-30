@testable import DieKarteiCore
import SwiftUI

// The der/die/das setup screen and Card Matching's picker as iOS has them: iOS's sections
// (ArticleGameSetupSections.swift, MatchingPickerSections.swift, linked), fed from Android's
// stores (`ArticleHistory`, `MatchingHistory`, `DeckLibrary`), rounds on iOS's game views.

/// Der · Die · Das, as iOS's `ArticleGameSetupView`: Your Progress, the round options, the Goethe
/// lists and the learner's decks. Not on Android: the Dictionary Shuffle and the coach's words
/// (both need the 42 MB Wiktionary database, which the app doesn't ship yet) and the AI topic
/// (the tutor has no noun-list prompt here yet).
struct ArticleGameSetupView: View {
    @State var history = ArticleHistory.shared
    @State var launch: GrammarLaunch?
    @State var errorMessage: String?
    @State var showRules = false
    /// The decks with enough nouns, read on appear (as iOS resolves its sources once).
    @State var deckPools: [ArticleDeckPool] = []

    @AppStorage("articleGame.questionCount") var questionCount = 10
    @AppStorage("articleGame.trickyFirst") var trickyFirst = true

    var body: some View {
        List {
            if !history.rounds.isEmpty {
                ArticleProgressSection(
                    rounds: history.rounds.count,
                    accuracy: ArticleRoundRules.recentAccuracy(history.rounds),
                    trickyCount: history.trickyCount,
                    onDrillTricky: {
                        start(GrammarLaunch.articleRound(topic: "Tricky Nouns", pool: history.trickyQuestions,
                                                         trickyBias: false))
                    }
                )
                .themedListRow()
            }
            ArticleOptionsSection(questionCount: $questionCount, trickyFirst: $trickyFirst).themedListRow()
            ArticleGoetheSection { level in
                start(GrammarLaunch.articleRound(level: level))
            }
            .themedListRow()
            if !deckPools.isEmpty {
                ArticleDeckSection(pools: deckPools) { pool in
                    start(GrammarLaunch.articleRound(topic: pool.topic, pool: pool.questions))
                }
                .themedListRow()
            }
            if let errorMessage {
                Section {
                    Label(errorMessage, decorativeSystemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        .navigationTitle("Der · Die · Das")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showRules = true } label: {
                    Image(systemName: "questionmark.circle").spokenAs("Gender rules")
                }
            }
        }
        .sheet(isPresented: $showRules) { ArticleRulesSheet() }
        .grammarLaunchCover($launch)
        .onAppear { deckPools = Self.deckPools() }
    }

    func start(_ round: GrammarLaunch?) {
        launch = round
        errorMessage = round == nil ? "Not enough nouns with articles in this source for a round." : nil
    }

    /// The learner's decks with enough nouns with articles for a round.
    static func deckPools() -> [ArticleDeckPool] {
        let library = DeckLibrary.shared
        return library.decks.compactMap { deck in
            let cards = library.cards(of: deck)
            guard cards.count >= ArticleGameService.minQuestions else { return nil }
            let questions = ArticleGameService.deckQuestions(from: MatchingSession.vocabCards(cards))
            guard questions.count >= ArticleGameService.minQuestions else { return nil }
            return ArticleDeckPool(id: deck.id, topic: deck.topic, questions: questions)
        }
    }
}

/// Card Matching, as iOS's `MatchingDeckPickerView`: Your Progress (with Tricky Pairs), the Goethe
/// levels and the learner's decks with enough pairs. Round size, tricky pairs and the coach
/// hand-off are in Settings ▸ Flashcards (iOS's keys).
struct MatchingDeckPickerView: View {
    @State var history = MatchingHistory.shared
    @State var launch: GrammarLaunch?
    /// The decks with enough cards, read on appear.
    @State var decks: [MatchingDeckChoice] = []

    var body: some View {
        List {
            if !history.rounds.isEmpty {
                MatchingProgressSection(rounds: history.rounds.count,
                                        accuracy: MatchingRoundRules.recentAccuracy(history.rounds),
                                        trickyCount: history.trickyCount)
            }
            MatchingGoetheSection { level in
                launch = .matching(history.goetheSession(level))
            }
            if !decks.isEmpty {
                MatchingDecksSection(decks: decks) { choice in
                    guard let deck = DeckLibrary.shared.decks.first(where: { $0.id == choice.id }) else { return }
                    launch = .matching(history.deckSession(deck))
                }
            }
        }
        .themedListScreen()
        .navigationTitle("Card Matching")
        .navigationBarTitleDisplayMode(.inline)
        .grammarLaunchCover($launch)
        .onAppear {
            let library = DeckLibrary.shared
            decks = library.decks.compactMap { deck in
                let count = library.cards(of: deck).count
                return count >= MatchingSession.minPairs
                    ? MatchingDeckChoice(id: deck.id, topic: deck.topic, cardCount: count) : nil
            }
        }
    }
}

/// The pairs the learner keeps missing, as iOS's `TrickyPairsView` (the list is iOS's).
struct TrickyPairsView: View {
    @State var history = MatchingHistory.shared

    var body: some View {
        TrickyPairsList(
            rows: history.tricky.map { MatchingTrickyRow($0) },
            onForget: { history.forget($0.key) },
            onReset: { history.reset() }
        )
    }
}
