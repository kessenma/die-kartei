//
//  KasusUnitView.swift
//  german-ai-flashcards
//
//  One case on the Grammatik path. Every unit runs the same loop, top to bottom:
//
//    Die Regel · The rule        a few lines, the endings table with this case lit, the Kasus-Check
//    Verstehen · Understand      the lesson (a sheet) and the concept drills the unit offers:
//                                Rollen, Wer macht was?, Die Probe (`KasusVerstehenSection`)
//    Geschichten · Stories       the bundled stories for this unit (Lesen → Markieren → Endungen)
//    Deine KI-Geschichten        „Neue Geschichte · New story (KI)“ and the tutor-written stories
//                                (Phase 3, behind the developer toggle; `KasusAIStorySection`)
//    Schnellrunde · Quick round  the endings drill, limited to the unit's cases
//    Deine Runden · Your rounds  the unit's last three rounds, and all of them in Verlauf
//    Mehr dazu · Also for this   the preposition cards on this case's group (3D stills), or
//                                der · die · das for the Nominativ
//
//  Rows that start a round end in a play glyph; rows that navigate get the list's chevron (the
//  same rule as `PrepositionHubView.sourceRow`).
//
//  An exercise row wears its task drawing (`GrammarTaskArt` through `GrammarTaskRow`), so Üben
//  reads as five different jobs rather than five tinted glyphs. A story row, the screen header and
//  „Mehr dazu“'s 3D stills are not one task shape, so they keep what they had.
//

import SwiftUI
import SwiftData

struct KasusUnitView: View {
    let unit: KasusUnit
    /// For the Nominativ's der · die · das row, which can make its own AI topics, and for the
    /// tutor-written stories. Without them those rows are left out.
    let modelManager: MLXModelManager?
    let mlxService: MLXGenerationService?

    @Environment(ActivityRouter.self) private var router
    @Environment(\.appTheme) private var appTheme
    @Environment(\.modelContext) private var modelContext
    /// Optional so previews and hosts without one still render; the download state then points
    /// at Settings ▸ Model in words.
    @Environment(SettingsRouter.self) private var settingsRouter: SettingsRouter?

    @Query private var rounds: [KasusRound]

    /// Settings ▸ Developer: „KI-Geschichten im Kasus-Pfad“.
    @AppStorage(KasusStoryGenerator.enabledKey) private var aiStoriesEnabled = KasusStoryGenerator.defaultEnabled
    /// The generation sheet, while it's up.
    @State private var generation: KasusGenerationJob?
    /// What the sheet asked to play; launched once the sheet has gone (a full-screen cover can't
    /// come up over a sheet).
    @State private var pendingSession: KasusSession?
    /// `ModelReadiness` reads the disk and publishes nothing; bumping this re-reads it.
    @State private var readinessToken = UUID()

    /// Nil until the learner opens or closes "Die Regel" by hand. Until then it is open until the
    /// unit's first round, so a returning learner lands on the exercises instead of the rule.
    @State private var ruleExpandedChoice: Bool?
    @State private var showKasusCheck = false
    /// Verstehen: the lesson sheet, and the exercise its Üben asked for, launched once the sheet
    /// has gone (a full-screen cover can't come up over a sheet).
    @State private var showLesson = false
    @State private var pendingConcept: GrammarDrillSession?

    /// Questions in one Schnellrunde (the registry's round size).
    private let quickRoundCount = KasusRoundStep.quick.meta.roundSize

    init(unit: KasusUnit, modelManager: MLXModelManager? = nil, mlxService: MLXGenerationService? = nil) {
        self.unit = unit
        self.modelManager = modelManager
        self.mlxService = mlxService
    }

    var body: some View {
        List {
            headerSection.themedListRow()
            ruleSection.themedListRow()
            verstehenSection.themedListRow()
            storiesSection
            aiStoriesSection
            quickRoundSection.themedListRow()
            roundsSection.themedListRow()
            moreSection.themedListRow()
        }
        .themedListScreen()
        .navigationTitle(unit.germanTitle)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showKasusCheck) {
            KasusCheckSheet()
        }
        .sheet(isPresented: $showLesson, onDismiss: launchPendingConcept) {
            KasusLessonView(
                unit: unit,
                onRead: { seconds in KasusService.recordLessonRead(unit: unit, seconds: seconds, in: modelContext) },
                onPractice: {
                    pendingConcept = GrammarDrillSession(kind: .roles, topic: .kasus(unit))
                    showLesson = false
                }
            )
        }
        .sheet(item: $generation, onDismiss: launchPendingSession) { job in
            KasusGenerationSheet(job: job, onPlay: { pendingSession = $0 })
        }
        .onAppear { readinessToken = UUID() }
        .onChange(of: mlxService?.isLoading) { readinessToken = UUID() }
    }

    // MARK: - Header

    private var headerSection: some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: unit.symbol)
                    .font(.title2)
                    .foregroundStyle(unit.color)
                    .frame(width: 44, height: 44)
                    .background(unit.color.opacity(0.12), in: RoundedRectangle(cornerRadius: appTheme.innerRadius(10), style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(unit.englishRole)
                        .font(.headline)
                    if let forms = unit.exampleForms {
                        Text(forms)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 8)
                Text(unit.levelLabel)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Level \(unit.levelLabel)")
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: - Die Regel

    private var hasPlayedUnit: Bool {
        rounds.contains { $0.unitRaw == unit.rawValue && !$0.isLessonRound }
    }

    private var isRuleExpanded: Binding<Bool> {
        Binding(
            get: { ruleExpandedChoice ?? !hasPlayedUnit },
            set: { ruleExpandedChoice = $0 }
        )
    }

    private var ruleSection: some View {
        Section {
            DisclosureGroup(isExpanded: isRuleExpanded) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(unit.ruleLines, id: \.self) { line in
                        HStack(alignment: .top, spacing: 8) {
                            Circle()
                                .fill(unit.color)
                                .frame(width: 5, height: 5)
                                .padding(.top, 7)
                            Text(kasusRich: line)
                                .font(.subheadline)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.vertical, 4)

                CaseEndingsTable(cases: unit.casesInPlay, highlight: unit.focusCase)
                    .padding(.vertical, 6)

                HStack(spacing: 18) {
                    Button {
                        showLesson = true
                    } label: {
                        Label(bi: "Lektion · Understand this case", systemImage: "lightbulb")
                            .font(.subheadline.weight(.medium))
                    }
                    .buttonStyle(.borderless)
                    Button {
                        showKasusCheck = true
                    } label: {
                        Label("Der Kasus-Check", systemImage: "questionmark.circle")
                            .font(.subheadline.weight(.medium))
                    }
                    .buttonStyle(.borderless)
                }
            } label: {
                BiText("Die Regel · The rule")
                    .font(.subheadline.weight(.semibold))
            }
        }
    }

    // MARK: - Verstehen

    private var verstehenSection: some View {
        KasusVerstehenSection(
            unit: unit,
            progress: KasusProgress(rounds: rounds),
            offered: KasusConceptBank.bundled.offered(for: unit),
            extra: GrammarTopic.kasus(unit).exercises().filter { $0.meta.placement == .verstehen && KasusConceptExercise(step: $0.step) == nil },
            onLesson: { showLesson = true },
            onExercise: { exercise in
                router.launch(.grammarDrill(GrammarDrillSession(kind: exercise.kind, topic: .kasus(unit))))
            },
            onDrill: { kind in
                router.launch(.grammarDrill(GrammarDrillSession(kind: kind, topic: .kasus(unit))))
            }
        )
    }

    private func launchPendingConcept() {
        guard let session = pendingConcept else { return }
        pendingConcept = nil
        router.launch(.grammarDrill(session))
    }

    // MARK: - Geschichten

    private var stories: [KasusStory] { KasusStoryBank.bundled.stories(for: unit) }

    /// One row per bundled story for this unit (KasusHubRows.swift), launched through the router
    /// as `.kasusStory`. Units without a story show nothing here.
    private var storiesSection: some View {
        KasusStoriesSection(unit: unit, progress: KasusProgress(rounds: rounds)) { session in
            router.launch(.kasusStory(session))
        }
    }

    // MARK: - Deine KI-Geschichten

    #if DEBUG
    /// `-kasus.debugGenerate <unit>` names this unit: the row shows as ready with the canned
    /// writer, since nothing is ever ready in a simulator that can't run MLX.
    private var debugLaunch: KasusGenerateDebug.Launch? {
        KasusGenerateDebug.fromLaunchArguments().flatMap { $0.unit == unit ? $0 : nil }
    }
    #endif

    private var aiAvailability: KasusGenerationAvailability {
        _ = readinessToken
        guard aiStoriesEnabled else { return .hidden }
        #if DEBUG
        if debugLaunch != nil { return .ready(.gemma4_E4B_german) }
        #endif
        guard let modelManager, mlxService != nil else { return .hidden }
        return KasusStoryGenerator.availability(selectedStoryModel: modelManager.selectedStoryModel, enabled: true)
    }

    private var aiTutorLabel: String? {
        #if DEBUG
        if let debugLaunch { return "Canned · \(debugLaunch.fixture.rawValue)" }
        #endif
        return nil
    }

    /// A German tutor is downloading or loading: the service doesn't say which model it's
    /// loading, so this reads the pick it loads, as Settings ▸ Model does.
    private var isTutorLoading: Bool {
        guard mlxService?.isLoading == true, let modelManager else { return false }
        return MLXModel.germanTutors.contains(modelManager.selectedMLXModel)
    }

    private var aiStoriesSection: some View {
        KasusAIStorySection(
            unit: unit,
            availability: aiAvailability,
            tutorLabel: aiTutorLabel,
            progress: KasusProgress(rounds: rounds),
            isDownloading: isTutorLoading,
            onNewStory: startGeneration,
            onGetTutor: settingsRouter.map { settings in { settings.route = .model } }
        )
    }

    /// Opens the generation sheet with the unit's own level. A story that fails the check falls
    /// back on the unit's first bundled story not played through yet.
    private func startGeneration() {
        #if DEBUG
        if let debugLaunch {
            let (generator, request) = KasusGenerateDebug.generator(for: debugLaunch)
            generation = KasusGenerationJob(generator: generator, request: request,
                                            tutorName: KasusGenerationCopy.tutorName(generator.writer.modelID))
            return
        }
        #endif
        guard case .ready(let model) = aiAvailability, let mlxService else { return }
        var request = KasusGenerationRequest(unit: unit, level: KasusStoryPlanner.defaultLevel(for: unit))
        let progress = KasusProgress(rounds: rounds)
        request.fallbackStoryID = stories.first {
            !progress.isDone(storyID: $0.id, unit: unit, step: .find) || !progress.isDone(storyID: $0.id, unit: unit, step: .fill)
        }?.id
        generation = KasusGenerationJob(generator: .live(model: model, service: mlxService), request: request,
                                        tutorName: KasusGenerationCopy.shortName(model))
    }

    private func launchPendingSession() {
        guard let session = pendingSession else { return }
        pendingSession = nil
        router.launch(.kasusStory(session))
    }

    private func quickRoundRow(_ kind: KasusDrillKind) -> some View {
        Button {
            router.launch(.grammarDrill(drillSession(kind)))
        } label: {
            GrammarTaskRow(icon: .art(kind.meta.art),
                           title: BilingualLabel.text(de: kind.meta.germanTitle, en: kind.meta.englishTitle),
                           subtitle: rowDetail(kind))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Üben

    /// The endings drills the registry files under Üben for this unit: the Schnellrunde, Bau das
    /// Wort, the Dativ-Verben once the Dativ is in play, the Blitzrunde.
    private var uebenKinds: [KasusDrillKind] {
        GrammarTopic.kasus(unit).exercises().filter { $0.meta.placement == .ueben }
    }

    private var quickRoundSection: some View {
        Section {
            ForEach(uebenKinds) { kind in
                quickRoundRow(kind)
            }
        } header: {
            BiText("Üben · Practice")
                .themedSectionHeader()
        } footer: {
            Text("Pick the article that fits the sentence, or in Bau das Wort just its ending. Every miss shows which case it is and why; the Blitzrunde saves the misses for the end.")
        }
    }

    private func rowDetail(_ kind: KasusDrillKind) -> String {
        switch kind {
        case .quick:
            return "\(quickRoundCount) Sätze · \(unit.casesInPlay.map(\.short).joined(separator: " + "))"
        case .blitz:
            let best = blitzBest.map { " · best \($0)" } ?? ""
            return "\(EndingsConfig.blitzSeconds) seconds, as many as you can\(best)"
        default:
            return kind.meta.blurb
        }
    }

    /// The Blitzrunde's personal best: the most right answers in one round of it here.
    private var blitzBest: Int? {
        let id = KasusRoundStep.blitz.roundID(topicKey: unit.rawValue)
        return rounds.filter { $0.storyID == id && $0.unitRaw == unit.rawValue }.map(\.firstTryCount).max()
    }

    private func drillSession(_ kind: KasusDrillKind) -> GrammarDrillSession {
        var session = GrammarDrillSession(kind: kind, topic: .kasus(unit))
        if kind == .blitz { session.personalBest = blitzBest }
        return session
    }

    // MARK: - Deine Runden

    /// This unit's rounds, newest first, without the record check's synthetic ones.
    private var unitRounds: [KasusRound] {
        rounds.filter { $0.unitRaw == unit.rawValue && $0.isListed }.sorted { $0.date > $1.date }
    }

    @ViewBuilder
    private var roundsSection: some View {
        let played = unitRounds
        if !played.isEmpty {
            Section {
                ForEach(played.prefix(3)) { round in
                    NavigationLink {
                        KasusRoundDetailView(round: round)
                    } label: {
                        KasusRoundRow(round: round, showsUnit: false)
                    }
                }
                NavigationLink {
                    KasusHistoryView(topic: .kasus(unit))
                } label: {
                    BiText(played.count > 3 ? "Alle anzeigen · All \(played.count)" : "Alle anzeigen · Show all")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.tint)
                }
            } header: {
                BiText("Deine Runden · Your rounds")
                    .themedSectionHeader()
            }
        }
    }

    // MARK: - Mehr dazu

    /// The preposition cards on this case's group, or der · die · das (KasusHubRows.swift).
    private var moreSection: some View {
        KasusMoreSection(unit: unit, articles: modelManager.flatMap { modelManager in
            mlxService.map { AnyView(ArticleGameSetupView(modelManager: modelManager, mlxService: $0)) }
        })
    }
}

// MARK: - Previews

#Preview("Kasus unit · 4 themes") {
    TabView {
        ForEach(AppTheme.allCases) { theme in
            NavigationStack {
                KasusUnitView(unit: .dativ)
            }
            .environment(\.appTheme, theme)
            .tabItem { Text(theme.label) }
        }
    }
    .environment(ActivityRouter())
    .inMemoryModelContainer(for: [LearnerProfile.self, StudyDay.self, KasusRound.self, GeneratedKasusStory.self])
}

#Preview("Kasus unit · Markieren played") {
    let container = try! ModelContainer(
        for: LearnerProfile.self, StudyDay.self, KasusRound.self, GeneratedKasusStory.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    )
    container.mainContext.insert(KasusRound(
        storyID: "ks-dat-a2-schluessel", unitRaw: KasusUnit.dativ.rawValue, stepRaw: KasusRoundStep.find.rawValue,
        askedCount: 26, firstTryCount: 21, durationSeconds: 190
    ))
    return NavigationStack {
        KasusUnitView(unit: .dativ)
    }
    .environment(ActivityRouter())
    .modelContainer(container)
}

#Preview("Kasus unit · rounds + Mehr dazu · 4 themes") {
    TabView {
        ForEach(AppTheme.allCases) { theme in
            NavigationStack {
                KasusUnitView(unit: .dativ)
            }
            .environment(\.appTheme, theme)
            .tabItem { Text(theme.label) }
        }
    }
    .environment(ActivityRouter())
    .modelContainer(KasusHistoryPreview.container())
}
