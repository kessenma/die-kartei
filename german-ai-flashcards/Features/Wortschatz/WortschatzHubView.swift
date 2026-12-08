//
//  WortschatzHubView.swift
//  german-ai-flashcards
//
//  The Goethe word box. One screen for all three lists: what is due today and one Start button,
//  the levels and word classes in scope, the Karteikasten chart, the options, and the doors to
//  browsing, previewing, Perfekt verbs, matching and der/die/das. The hub is the session's setup
//  screen, so Start goes straight into the cards.
//
//  Progress lives on one merged SRS deck (`DeckStore.fetchOrCreateWortschatzDeck`), one card per
//  headword across the cumulative lists; the scope only decides which of those cards are in play.
//  The sections are in WortschatzHubSections.swift, shared with Android's hub.
//

import SwiftUI
import SwiftData

struct WortschatzHubView: View {
    @Bindable var coordinator: GenerationCoordinator
    /// Preselect these levels on first appear (the pyramid's A1 and A2 layers land here).
    var initialLevels: Set<GoetheLevel>? = nil

    @Environment(ActivityRouter.self) private var router
    @Environment(SettingsRouter.self) private var settingsRouter: SettingsRouter?
    @Environment(\.modelContext) private var modelContext
    @Environment(\.appTheme) private var theme

    @Query(filter: #Predicate<SavedDeck> { $0.generatorRaw == "goethe-srs" }) private var srsDecks: [SavedDeck]
    @Query private var studyDays: [StudyDay]

    @AppStorage(WortschatzScope.levelsKey) private var levelsRaw = ""
    @AppStorage(WortschatzScope.wordTypesKey) private var wordTypesRaw = ""
    @AppStorage(WortschatzPrefs.styleKey) private var styleRaw = FlashcardStyle.anki.rawValue
    @AppStorage(WortschatzPrefs.newPerDayKey) private var newPerDay = WortschatzPrefs.newPerDayDefault
    @AppStorage(WortschatzPrefs.sessionCapKey) private var sessionCap = WortschatzPrefs.sessionCapDefault

    @State private var showingInfo = false
    @State private var appliedInitialLevels = false

    private var deckStore: DeckStore { DeckStore(modelContext: modelContext) }

    private var deck: SavedDeck? { srsDecks.first { $0.topic == DeckStore.wortschatzTopic } }

    private var scope: WortschatzScope {
        WortschatzScope.decode(levelsRaw: levelsRaw, wordTypesRaw: wordTypesRaw)
    }

    private var scopeBinding: Binding<WortschatzScope> {
        Binding(get: { scope }, set: { setScope($0) })
    }

    private func setScope(_ new: WortschatzScope) {
        levelsRaw = new.levelsRaw
        wordTypesRaw = new.wordTypesRaw
    }

    private var style: FlashcardStyle {
        guard let s = FlashcardStyle(rawValue: styleRaw), s != .default else { return .anki }
        return s
    }

    private var leitnerSession: Int { deck?.quizResults.count ?? 0 }

    private var budgetRemaining: Int {
        StudyLogService.newWordBudgetRemaining(studyDays, newPerDay: newPerDay)
    }

    private var inScopeCards: [SavedCard] {
        (deck?.cards ?? []).filter { WortschatzService.inScope($0, scope) }
    }

    /// Before the deck exists every word in scope is unseen; after, the service counts.
    private var summary: WortschatzService.Summary {
        if let deck {
            return WortschatzService.summary(
                cards: deck.cards, scope: scope, style: style,
                leitnerSession: leitnerSession, budgetRemaining: budgetRemaining
            )
        }
        let unseen = GoetheVocabService.words(in: scope).count
        return .init(due: 0, new: min(unseen, budgetRemaining), unseen: unseen, known: 0, total: unseen)
    }

    private var pausedProgress: DeckSessionProgress? {
        guard let deck, let data = deck.pausedProgressData else { return nil }
        return try? JSONDecoder().decode(DeckSessionProgress.self, from: data)
    }

    var body: some View {
        List {
            logoSection
            heroSection
            todaySection
            scopeSection
            karteikastenSection
            optionsSection
            moreSection
        }
        .themedListScreen()
        .navigationTitle("Wortschatz")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingInfo = true
                } label: {
                    Image(systemName: "info.circle")
                }
            }
        }
        .sheet(isPresented: $showingInfo) {
            WortschatzInfoSheet()
        }
        .task {
            if let initialLevels, !appliedInitialLevels {
                appliedInitialLevels = true
                var updated = scope
                updated.levels = initialLevels
                setScope(updated)
            }
            if deck == nil {
                _ = deckStore.fetchOrCreateWortschatzDeck()
            }
        }
    }

    // MARK: - Sections

    private var logoSection: some View {
        Section {
            HStack {
                Spacer()
                Image("logo-goethe")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 36)
                Spacer()
            }
            .listRowBackground(Color.clear)
        }
    }

    private var heroSection: some View {
        let current = summary
        let offersMore: Bool = current.new == 0 && current.unseen > 0
        return WortschatzHeroSection(
            summary: current,
            scopeSummary: scope.summary,
            newPerDay: newPerDay,
            paused: pausedProgress,
            onStart: { launchStart() },
            onLearnMore: offersMore ? { learnMore() } : nil,
            onResume: { resumePaused() }
        )
    }

    /// What you went through today, word by word: right or missed, and when it comes back.
    @ViewBuilder
    private var todaySection: some View {
        let cards = todaysCards
        if !cards.isEmpty {
            WortschatzTodaySection(
                cards: cards,
                today: WortschatzService.today(cards),
                scope: scope,
                style: style,
                leitnerSession: leitnerSession,
                previewCount: todayPreviewCount
            )
        }
    }

    private var scopeSection: some View {
        WortschatzScopeSection(scope: scopeBinding, total: summary.total)
    }

    private var karteikastenSection: some View {
        let current = summary
        return WortschatzKarteikastenSection(
            buckets: WortschatzService.karteikasten(inScopeCards, style: style),
            style: style, known: current.known, total: current.total
        )
    }

    private var optionsSection: some View {
        var openSettings: (() -> Void)? = nil
        if let settingsRouter {
            openSettings = { settingsRouter.route = .cards }
        }
        return WortschatzOptionsSection(onMoreSettings: openSettings)
    }

    private var moreSection: some View {
        Section {
            NavigationLink {
                WortschatzBrowseView(initialScope: scope, style: style)
            } label: {
                ActivityRow("Browse all words", "Every word with its status", "magnifyingglass")
            }

            Button(action: launchPreview) {
                ActivityRow(String.bi("Vorschau · Preview"), "Flip through \(min(sessionCap, summary.total)) words, nothing is scored", "rectangle.on.rectangle")
            }
            .buttonStyle(.plain)

            NavigationLink {
                PastTenseLevelView(level: pastTenseLevel, onStartStudy: launchPastTense)
            } label: {
                ActivityRow(String.bi("Perfekt-Verben · Past tense verbs"), "sein or haben, participles, separable prefixes", "clock.arrow.circlepath")
            }

            NavigationLink {
                MatchingDeckPickerView(modelManager: coordinator.modelManager)
            } label: {
                ActivityRow(String.bi("Karten-Paare · Card matching"), "Fast form ↔ meaning warm-up", "square.grid.2x2.fill")
            }

            NavigationLink {
                ArticleGameSetupView(modelManager: coordinator.modelManager, mlxService: coordinator.mlxService)
            } label: {
                ActivityRow("Der · Die · Das", "Guess each noun's gender", "textformat.abc")
            }
        } header: {
            Text("More").themedSectionHeader()
        }
        .themedListRow()
    }

    private var pastTenseLevel: PastTenseLevel {
        switch scope.orderedLevels.first ?? .a1 {
        case .a1: .a1
        case .a2: .a2
        case .b1: .b1
        }
    }

    // MARK: - Launchers

    private func launchStart() {
        launch(newBudget: budgetRemaining)
    }

    private func learnMore() {
        // Read the budget before widening it: the query reflects the bonus at once, so reading
        // after would count the ten twice.
        let budget = budgetRemaining + WortschatzPrefs.bonusStep
        StudyLogService.addNewWordBonus(WortschatzPrefs.bonusStep, in: modelContext)
        launch(newBudget: budget)
    }

    /// The words rated today, missed ones first. The hub shows the first few; Browse has them all.
    private var todaysCards: [SavedCard] { WortschatzService.todaysCards(deck?.cards ?? []) }
    private let todayPreviewCount = 6

    private func launch(newBudget: Int) {
        guard let session = deckStore.wortschatzSession(
            scope: scope, style: style, newBudget: newBudget, sessionCap: sessionCap
        ) else { return }
        router.launch(.cardDeck(session))
    }

    private func launchPreview() {
        guard let session = deckStore.wortschatzPreviewSession(scope: scope, count: sessionCap) else { return }
        router.launch(.cardDeck(session))
    }

    private func resumePaused() {
        guard let deck, let session = deckStore.resumeSession(for: deck) else { return }
        router.launch(.cardDeck(session))
    }

    private func launchPastTense(_ cards: [VocabCard], _ topic: String, _ style: FlashcardStyle, _ label: String) {
        router.launch(.cardDeck(deckStore.pastTenseSession(cards: cards, topic: topic, style: style, label: label)))
    }
}

// MARK: - Preview

@MainActor
private func hubPreview(_ theme: AppTheme) -> some View {
    NavigationStack {
        WortschatzHubView(coordinator: GenerationCoordinator(modelManager: MLXModelManager()))
    }
    .environment(ActivityRouter())
    .environment(SettingsRouter())
    .environment(\.appTheme, theme)
    .inMemoryModelContainer(for: [SavedDeck.self, SavedCard.self, QuizResult.self, StudyDay.self])
}

#Preview("Wortschatz · System")   { hubPreview(.klar) }
#Preview("Wortschatz · Soft")     { hubPreview(.sanft) }
#Preview("Wortschatz · Notebook") { hubPreview(.kritzel) }
#Preview("Wortschatz · Bauhaus")  { hubPreview(.grundform) }
