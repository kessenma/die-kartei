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

// MARK: - Spiele setup

/// The Spiele setup screen, as iOS's `GameSetupView` (Features/Spiele/Setup): the game's own
/// options, then where the words come from: the Goethe lists and the learner's decks (iOS's
/// `GameSourceSection` rows, linked), a thin deck opening iOS's shortfall sheet. Android has no
/// Deutschkurs courses yet (8.4), so that section stays hidden. The rows, the round's words and
/// the top-ups are `GameSources` (DieKarteiCore); this view reads `DeckLibrary` for them.
struct GameSetupView<Options: View>: View {
    let kind: SpielKind
    /// Popper's and Runner's limits, which change with the mode and the pictures-only switch
    /// (nil: the kind's own).
    var requirementsOverride: GameWordRequirements? = nil
    /// The game's own toggles, shown in their own section.
    @ViewBuilder var options: () -> Options
    /// Called with a pool already fitted to this game's limits.
    let start: (GameWordPool) -> Void

    @State var summaries: [GameSourceSummary] = []
    @State var resolved = false
    /// The source the learner tapped that didn't have enough words.
    @State var shortfall: GameSourceSummary?
    @State var errorMessage: String?

    var requirements: GameWordRequirements { requirementsOverride ?? kind.requirements }

    var body: some View {
        List {
            Section {
                options()
            } header: {
                Text("Einstellungen · Options").themedSectionHeader()
            }
            .themedListRow()

            GameSourceSection(rows: summaries.filter(\.isGoethe), header: "Goethe · Wortlisten",
                              footer: "Works before you have built a single deck.", choose: choose)

            if summaries.contains(where: \.isDeck) {
                GameSourceSection(rows: summaries.filter(\.isDeck), header: "Deine Stapel · Your decks",
                                  choose: choose)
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
            // Rebuilt on every appearance: a deck may have gained cards since.
            summaries = SpieleWords.summaries(requirements: requirements)
            resolved = true
        }
        .sheet(item: $shortfall) { row in
            GameShortfallSheet(kind: kind, row: row, base: SpieleWords.pool(for: row.source),
                               otherDecks: SpieleWords.topUpDecks(for: row),
                               requirementsOverride: requirementsOverride) { pool in
                launch(pool)
            }
        }
    }

    func choose(_ row: GameSourceSummary) {
        guard row.isEnough else {
            shortfall = row
            return
        }
        launch(SpieleWords.pool(for: row.source))
    }

    func launch(_ pool: GameWordPool) {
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

/// The Spiele sources read from Android's decks (iOS: `GameWordResolver` over SwiftData).
@MainActor
enum SpieleWords {
    static func words(of deck: DeckRecord) -> [GameWord] {
        DeckLibrary.shared.cards(of: deck).compactMap { GameWord($0, deckID: deck.id) }
    }

    /// The setup rows: the Goethe levels, then every deck with a word that fits.
    static func summaries(requirements: GameWordRequirements) -> [GameSourceSummary] {
        var rows = GameSources.goetheRows(requirements: requirements)
        for deck in DeckLibrary.shared.decks {
            if let row = GameSources.row(source: .deck(deck.id), title: deck.topic, words: words(of: deck),
                                         requirements: requirements, deckID: deck.id,
                                         generatorRaw: deck.generatorRaw) {
                rows.append(row)
            }
        }
        return rows
    }

    static func pool(for source: GameWordSource) -> GameWordPool {
        switch source {
        case .goethe(let level):
            return GameWordPool(words: GameSources.goetheCandidates(level), label: "Goethe \(level.rawValue)",
                                source: source, deckID: nil, generatorRaw: "goethe")
        case .deck(let id):
            guard let deck = DeckLibrary.shared.decks.first(where: { $0.id == id }) else {
                return GameWordPool(words: [], label: "Deck", source: source, deckID: nil)
            }
            return GameWordPool(words: words(of: deck), label: deck.topic, source: source, deckID: deck.id,
                                generatorRaw: deck.generatorRaw)
        case .deckMix, .course, .aiTopic:
            // Not offered on Android's setup (no mix picker, courses or tutor topic here yet).
            return GameWordPool(words: [], label: "", source: source, deckID: nil)
        }
    }

    /// The other decks that could join a deck that fell short.
    static func topUpDecks(for row: GameSourceSummary) -> [GameTopUpDeck] {
        guard case .deck(let picked) = row.source else { return [] }
        return DeckLibrary.shared.decks.compactMap { deck in
            guard deck.id != picked else { return nil }
            let words = words(of: deck)
            return words.isEmpty ? nil : GameTopUpDeck(id: deck.id, topic: deck.topic, words: words)
        }
    }
}

/// Where a finished Spiel goes, as iOS's `SpieleScoringService.record`: the time and solved words
/// into the day's own games bucket, and the words that beat the learner to Coach's Notes as
/// encounters (no production claim).
@MainActor
enum SpieleScoring {
    static func record(_ result: SpieleRoundResult) {
        guard result.attempted > 0 || result.durationSeconds > 0 else { return }
        StudyLog.shared.record(.games(result.solved), seconds: result.durationSeconds)
        let missed = result.missedWords
        if !missed.isEmpty {
            CoachMemory.shared.noteVocabEncounters(missed.map { (german: $0.german, english: $0.english) },
                                                   source: "spiel.\(result.kind.rawValue)")
        }
    }
}
