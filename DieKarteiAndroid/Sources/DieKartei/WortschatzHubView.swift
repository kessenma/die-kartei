@testable import DieKarteiCore
@testable import KarteiStore
import SwiftUI

/// The Wortschatz hub, as iOS's `WortschatzHubView`: what is due today with one Start button (a
/// paused session above it), today's words, the levels and word classes in scope, Der
/// Karteikasten, the options, and More. The sections are iOS's own (WortschatzHubSections.swift,
/// linked); this view feeds them from `StudyStore` and starts sessions in `CardPlayerView`.
struct WortschatzHubView: View {
    @State var store = StudyStore.shared
    @State var log = StudyLog.shared

    @AppStorage(WortschatzScope.levelsKey) var levelsRaw = ""
    @AppStorage(WortschatzScope.wordTypesKey) var wordTypesRaw = ""
    @AppStorage(WortschatzPrefs.styleKey) var styleRaw = FlashcardStyle.anki.rawValue
    @AppStorage(WortschatzPrefs.newPerDayKey) var newPerDay = WortschatzPrefs.newPerDayDefault
    @AppStorage(WortschatzPrefs.sessionCapKey) var sessionCap = WortschatzPrefs.sessionCapDefault

    @State var showingInfo = false
    @State var playing: CardPlayerDeck?
    /// The player goes straight back into the paused session.
    @State var resuming = false
    /// A der/die/das round from More.
    @State var launch: GrammarLaunch?

    var scope: WortschatzScope {
        WortschatzScope.decode(levelsRaw: levelsRaw, wordTypesRaw: wordTypesRaw)
    }

    var scopeBinding: Binding<WortschatzScope> {
        Binding(get: { scope }, set: { setScope($0) })
    }

    func setScope(_ new: WortschatzScope) {
        levelsRaw = new.levelsRaw
        wordTypesRaw = new.wordTypesRaw
    }

    var style: FlashcardStyle {
        guard let s = FlashcardStyle(rawValue: styleRaw), s != .default else { return .anki }
        return s
    }

    var budgetRemaining: Int {
        StudyStreak.newWordBudgetRemaining(log.days, newPerDay: newPerDay)
    }

    var pausedProgress: DeckSessionProgress? {
        // Re-read after the player closes (`playing` changes).
        _ = playing
        return PausedSessions.load(SyncSingletonDecks.wortschatzDeckID)
    }

    var body: some View {
        let box = store.box
        let session = store.leitnerSession
        let current = WortschatzService.summary(cards: box, scope: scope, style: style,
                                                leitnerSession: session, budgetRemaining: budgetRemaining)
        let todays = WortschatzService.todaysCards(box)
        return List {
            logoSection
            WortschatzHeroSection(
                summary: current,
                scopeSummary: scope.summary,
                newPerDay: newPerDay,
                paused: pausedProgress,
                onStart: { start(newBudget: budgetRemaining) },
                onLearnMore: current.new == 0 && current.unseen > 0 ? { learnMore() } : nil,
                onResume: { resumePaused() }
            )
            if !todays.isEmpty {
                WortschatzTodaySection(
                    cards: todays,
                    today: WortschatzService.today(todays),
                    scope: scope,
                    style: style,
                    leitnerSession: session
                )
            }
            WortschatzScopeSection(scope: scopeBinding, total: current.total)
            WortschatzKarteikastenSection(
                buckets: WortschatzService.karteikasten(box.filter { WortschatzService.inScope($0, scope) }, style: style),
                style: style, known: current.known, total: current.total
            )
            WortschatzOptionsSection()
            moreSection
        }
        .themedListScreen()
        .navigationTitle("Wortschatz")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingInfo = true } label: {
                    Image(systemName: "info.circle").spokenAs("About the word lists")
                }
            }
        }
        .sheet(isPresented: $showingInfo) { WortschatzInfoSheet() }
        .fullScreenCover(item: $playing) { deck in
            NavigationStack {
                CardPlayerView(deck: deck, autoStart: true, initialStyle: style, autoResume: resuming) {
                    playing = nil
                }
            }
        }
        .grammarLaunchCover($launch)
    }

    var logoSection: some View {
        Section {
            HStack {
                Spacer()
                Image("logo-goethe", bundle: .module)
                    .resizable()
                    .scaledToFit()
                    .frame(height: 36)
                    .accessibilityHidden(true)
                Spacer()
            }
            .listRowBackground(Color.clear)
        }
    }

    /// iOS's More, the rows Android has: Browse, Card Matching and Der · Die · Das. Vorschau and
    /// Perfekt verbs aren't on Android yet.
    var moreSection: some View {
        Section {
            NavigationLink {
                WortschatzBrowseView(initialScope: scope, style: style)
            } label: {
                ActivityRow("Browse all words", "Every word with its status", "magnifyingglass")
            }
            NavigationLink {
                MatchingDeckPickerView()
            } label: {
                ActivityRow("Card Matching", "Fast form ↔ meaning warm-up", "square.grid.2x2.fill")
            }
            NavigationLink {
                ArticleGameSetupView()
            } label: {
                ActivityRow("Der · Die · Das", "Guess each noun's gender", "textformat.abc")
            }
        } header: {
            Text("More").themedSectionHeader()
        }
        .themedListRow()
    }

    // MARK: - Launchers

    func learnMore() {
        // Read the budget before widening it, as iOS does.
        let budget = budgetRemaining + WortschatzPrefs.bonusStep
        log.addNewWordBonus(WortschatzPrefs.bonusStep)
        start(newBudget: budget)
    }

    /// As iOS's Wortschatz session: the plan's cards, its result labelled with what it held.
    func start(newBudget: Int) {
        let scope = scope
        guard let session = store.session(scope: scope, style: style, newBudget: newBudget, sessionCap: sessionCap) else { return }
        resuming = false
        playing = deck(session.cards, label: "\(session.due) due · \(session.fresh) new · \(scope.summary)", topic: scope.topic)
    }

    func resumePaused() {
        guard let progress = PausedSessions.load(SyncSingletonDecks.wortschatzDeckID),
              let words = progress.cardGermanWords, let cards = store.cards(forWords: words) else { return }
        resuming = true
        playing = deck(cards, label: nil, topic: scope.topic)
    }

    func deck(_ cards: [CardRecord], label: String?, topic: String) -> CardPlayerDeck {
        let store = store
        return CardPlayerDeck(
            deckID: SyncSingletonDecks.wortschatzDeckID, topic: topic, cards: cards,
            leitnerSession: store.leitnerSession, subDeckLabel: label,
            applyAnki: { store.rate($0, $1) },
            applyLeitner: { store.leitner($0, correct: $1) },
            noteAnswer: { _, _ in })
    }
}

/// Every Goethe word with its status, as iOS's `WortschatzBrowseView`: the list is iOS's
/// (WortschatzBrowseList.swift, linked), joined to `StudyStore` and the games' histories
/// (`ArticleHistory`, `MatchingHistory`) for the Tricky filter. No word sheet yet.
struct WortschatzBrowseView: View {
    let initialScope: WortschatzScope
    let style: FlashcardStyle
    var initialStatus: WortschatzStatusFilter? = nil

    @State var store = StudyStore.shared
    @State var articles = ArticleHistory.shared
    @State var matching = MatchingHistory.shared

    var body: some View {
        let cards = store.cards
        let trickyNouns = articles.trickyWordKeys
        let trickyPairs = matching.trickyWordKeys
        WortschatzBrowseList(
            initialScope: initialScope,
            style: style,
            initialStatus: initialStatus,
            leitnerSession: store.leitnerSession,
            lookup: WortschatzBrowseLookup(
                card: { cards[$0.word] },
                articleTricky: { trickyNouns.contains(ArticleGameService.key(for: $0.word)) },
                matchingTricky: { trickyPairs.contains(ArticleGameService.key(for: $0.word)) }
            )
        )
    }
}
