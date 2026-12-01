@testable import DieKarteiCore
@testable import KarteiStore
import SwiftUI

/// What the Lernpyramide reads on Android: iOS's inputs (`PyramidService.snapshot`), from
/// Android's stores. Read once per appearance (the cards come from the database).
@MainActor
struct PyramidInputs {
    var snapshot = PyramidSnapshot()
    var cards: [CardRecord] = []
    var wellHeldConversations = 0
    var layers: [PyramidLayerState] = []
    var counts = PyramidGuide.Counts()
    var coach = PyramidCoachAreas.Inputs()
    var placement: PlacementResult?
    var hasConversations = false

    @MainActor
    static func read() -> PyramidInputs {
        let cards = AppDatabase.records?.records(CardRecord.self) ?? []
        let prepositions = PrepositionHistory.shared.stats
        let articles = ArticleHistory.shared.stats
        let matching = MatchingHistory.shared.stats
        let memory = CoachMemory.shared.memory
        let chats = ChatHistory.shared.chats
        let placement = PlacementService.current
        let summaries = chats.map { try? $0.summary?.decoded(as: ConversationSummary.self) }
        let snapshot = PyramidService.snapshot(
            prepositionStats: prepositions,
            cards: cards,
            storyAttempts: StoryLibrary.shared.attempts,
            grammar: memory.grammar,
            conversationsLogged: StudyLog.shared.days.reduce(0) { $0 + $1.count("conversations") },
            articleStats: articles,
            matchingStats: matching,
            placement: placement,
            conversationSummaries: summaries
        )
        let now = Date()
        var inputs = PyramidInputs()
        inputs.snapshot = snapshot
        inputs.cards = cards
        inputs.wellHeldConversations = ConversationQualityService.wellHeldCount(summaries)
        inputs.layers = PyramidService.layers(from: snapshot)
        inputs.placement = placement
        inputs.hasConversations = !chats.isEmpty
        inputs.counts = PyramidGuide.Counts(
            trickyPrepositions: prepositions.filter(\.isTricky).count,
            trickyNouns: articles.filter(\.isTricky).count,
            trickyPairs: matching.filter(\.isTricky).count,
            dueCards: cards.filter { ($0.nextReviewDate ?? .distantFuture) <= now }.count,
            grammar: memory.grammar
        )
        inputs.coach = PyramidCoachAreas.Inputs(
            grammar: memory.grammar,
            placement: placement,
            learnedWords: PyramidService.learnedWords(cards: cards, articleStats: articles, matchingStats: matching).count,
            trickyWords: inputs.counts.trickyPairs + inputs.counts.trickyNouns,
            trickyNouns: inputs.counts.trickyNouns,
            trickyPrepositions: inputs.counts.trickyPrepositions,
            slips: memory.slips.count
        )
        return inputs
    }
}

/// iOS's weekly journey snapshot (`ProgressSnapshotService.recordIfDue`), from Android's stores:
/// the numbers behind the Monatsbericht and, later, Dein Weg. Cheap when one isn't due.
@MainActor
enum ProgressSnapshots {
    static func recordIfDue(now: Date = Date()) {
        guard AppDatabase.records != nil, ProgressSnapshotLog.isDue(now: now) else { return }
        let inputs = PyramidInputs.read()
        let days = StudyLog.shared.days
        ProgressSnapshotLog.record(
            snapshot: inputs.snapshot,
            wellHeldConversations: inputs.wellHeldConversations,
            streak: StudyLog.shared.streak,
            level: ExperienceService.level(for: days),
            grammar: CoachMemory.shared.memory.grammar,
            cards: inputs.cards,
            now: now
        )
    }
}

/// iOS's Lernpyramide (Fortschritt ▸ Der Weg, Home's pyramid row): the summary, Wo du stehst, the
/// layers and Einstufung are iOS's sections (PyramidRows.swift). iOS draws a live 3D stack at the
/// top; Android draws the 2D glyph there (no live 3D yet, task 9.x).
struct PyramidView: View {
    @State var settings = LearnerSettings.shared
    @State var inputs = PyramidInputs()
    @State var showPlacement = false
    /// A weak spot's 30-second lesson, or a der/die/das round (Wo du stehst's taps).
    @State var lessonFocus: GrammarFocus?
    @State var launch: GrammarLaunch?
    /// The Goethe level a der/die/das round draws from (Home's key).
    @AppStorage("level") var levelRaw = GoetheLevel.a1.rawValue

    var body: some View {
        let layers = inputs.layers
        List {
            Section {
                PyramidGlyph(layers: layers)
                    .frame(width: 220, height: 170)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                PyramidSummaryRow(layers: layers)
            } header: {
                Text(PyramidSummaryRow.header).themedSectionHeader()
            } footer: {
                Text(PyramidSummaryRow.footer)
                    .font(.caption2)
            }
            .themedListRow()

            coachSection

            PyramidLayersSection(layers: layers, counts: inputs.counts) { id in
                PyramidLayerDestination(id: id)
            }

            PyramidPlacementSection(placement: inputs.placement, layers: layers, host: settings) {
                showPlacement = true
            }
        }
        .navigationTitle("Lernpyramide")
        .navigationBarTitleDisplayMode(.inline)
        .themedListScreen()
        .onAppear {
            inputs = PyramidInputs.read()
            // Fires the layer-complete celebration for any layer that finished since the last visit.
            for layer in inputs.layers where layer.isComplete {
                CelebrationCenter.shared.presentLayerComplete(layer.id, manager: settings)
            }
        }
        .sheet(isPresented: $showPlacement) {
            PlacementQuizView(modelManager: settings) { _ in
                inputs = PyramidInputs.read()
            }
        }
        .sheet(item: $lessonFocus) { focus in
            GrammarLessonSheet(focus: focus)
        }
        .grammarLaunchCover($launch)
    }

    // MARK: - Wo du stehst

    /// iOS's `PyramidCoachSection`: the shared rows, each opening Android's screen for its area.
    @ViewBuilder
    var coachSection: some View {
        let rows = PyramidCoachAreas.rows(inputs.coach)
        if !rows.isEmpty {
            Section {
                ForEach(rows) { row in
                    areaRow(row)
                }
                NavigationLink { CoachNotesView() } label: {
                    Label("The coach's full notes", decorativeSystemImage: "brain.head.profile")
                        .font(.subheadline)
                }
            } header: {
                Text(PyramidCoachAreaLabel.header).themedSectionHeader()
            } footer: {
                Text(PyramidCoachAreas.footer(hasCheck: PyramidCoachAreas.hasCheck(inputs.placement)))
                    .font(.caption2)
            }
            .themedListRow()
        }
    }

    @ViewBuilder
    func areaRow(_ row: PyramidCoachArea) -> some View {
        switch row.route {
        case .articleGame:
            NavigationLink { ArticleGameSetupView() } label: { PyramidCoachAreaLabel(area: row) }
        case .prepositionHub:
            NavigationLink { PraepositionenHubView() } label: { PyramidCoachAreaLabel(area: row) }
        case .grammarHub:
            NavigationLink { GrammatikView() } label: { PyramidCoachAreaLabel(area: row) }
        case .focus(let focus):
            // As Home's Up Next does for a weak spot: Artikel starts a round, a focus with an
            // Android drill pushes it, the rest get the 30-second lesson.
            if focus == .artikel {
                Button { launch = GrammarLaunch.articleRound(level: GoetheLevel(rawValue: levelRaw) ?? .a1) } label: {
                    PyramidCoachAreaLabel(area: row, chevron: true)
                }
                .buttonStyle(.plain)
            } else if GrammarDrillScreen.has(focus) {
                NavigationLink { GrammarDrillScreen(focus: focus) } label: { PyramidCoachAreaLabel(area: row) }
            } else {
                Button { lessonFocus = focus } label: { PyramidCoachAreaLabel(area: row, chevron: true) }
                    .buttonStyle(.plain)
            }
        case .trickyPairs:
            NavigationLink { TrickyPairsView() } label: { PyramidCoachAreaLabel(area: row) }
        case .drillDeck:
            NavigationLink { DrillDeckView() } label: { PyramidCoachAreaLabel(area: row) }
        case .none:
            PyramidCoachAreaLabel(area: row)
        }
    }
}

/// Fortschritt ▸ Gespräche on Android: iOS's list over Android's saved conversations.
struct ConversationQualityView: View {
    @State var history = ChatHistory.shared

    var body: some View {
        ConversationQualityList(stats: ConversationQualityService.distribution(
            history.chats.map { try? $0.summary?.decoded(as: ConversationSummary.self) }
        ))
    }
}
