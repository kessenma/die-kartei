//
//  PrepositionHubView.swift
//  german-ai-flashcards
//
//  The preposition launcher: every exercise built on `prepositions.json` in one place — the
//  Kasus drill (which case does this preposition take?), the bundled fill-in-the-blank sets,
//  the flip-card reference deck, and a meaning-matching round through the existing matching
//  game. The progress strip on top reads the persisted `PrepositionRound` / `PrepositionStat`
//  history, and the toolbar's question mark opens the cheat sheet.
//
//  Deliberately no single-case rounds: a round of nothing but Dativ prepositions has the same
//  answer every time. Every Kasus launcher mixes at least two groups.
//
//  Two tracks (2026-10-03, docs/VERB_PREPOSITIONS.md): „Ort & Zeit“, where the preposition
//  decides the case, and „Verb + Präposition“, where the verb pair does (warten auf + Akk, moving
//  or not). They share the options and the round machinery but keep their own progress: verb
//  rounds carry a "Verben" topic and `verb:` stat keys, filtered apart here.
//

import SwiftUI
import SwiftData

struct PrepositionHubView: View {
    /// Owns the picture-mode setting; the drill needs the same value, so it lives on the
    /// manager rather than in a view-local @AppStorage that would drift from it.
    var modelManager: MLXModelManager
    /// Only the tutor-scene mock needs this, and only to push the real Model screen behind its
    /// Download button. Optional so the two previews below keep constructing this view with one
    /// argument.
    var mlxService: MLXGenerationService?

    @Query(sort: \PrepositionRound.date, order: .reverse) private var rounds: [PrepositionRound]
    @Query private var stats: [PrepositionStat]
    @Environment(ActivityRouter.self) private var router
    @Environment(\.modelContext) private var modelContext
    @Environment(\.appTheme) private var appTheme

    @AppStorage("prepositions.questionCount") private var questionCount = 10
    @AppStorage("prepositions.trickyFirst") private var trickyFirst = true
    @AppStorage("prepositions.includeAdvanced") private var includeAdvanced = false
    @AppStorage("prepositions.showHints") private var showHints = false
    /// Tints the matching board's German column by case (and shows the legend). Off makes the
    /// round a pure meaning recall with no color to lean on.
    @AppStorage("prepositions.matchColorCoded") private var matchColorCoded = true

    /// Which track the hub shows. Remembered, so a learner drilling verb pairs for a test comes
    /// back to them.
    @AppStorage("prepositions.track") private var track: Track = .ort

    /// A deep link's track (the Verben room, a verbenPraepositionen route). Seeds the remembered
    /// track once on arrival; nil leaves the learner where they last were.
    var initialTrack: Track? = nil
    @State private var seededTrack = false

    /// The two tracks (`PrepositionTrack`, PrepositionDrill.swift, shared with Android).
    typealias Track = PrepositionTrack

    /// The verb review box's counts for the Wiederholen rows, read on appear (and so again on the
    /// way back from a review). Not a live @Query: reading the box's 42 cards in `body` sent this
    /// hub into an endless re-render whenever a screen was pushed over it, which froze the app.
    @State private var reviewCounts = VerbPrepositionService.counts(nil)
    @State private var showRules = false
    @State private var showsTutorLab = false
    @State private var errorMessage: String?

    /// The rounds and stats of the track on screen. Verb pairs live in the same tables under a
    /// "Verben" topic and `verb:` keys (VerbPrepositionService).
    private var trackRounds: [PrepositionRound] {
        rounds.filter { VerbPrepositionService.isVerbTopic($0.topic) == (track == .verb) }
    }

    private var trickyCount: Int {
        stats.filter { $0.isTricky && VerbPrepositionService.isVerbStat($0.key) == (track == .verb) }.count
    }

    /// First-try accuracy across the most recent rounds, as a whole percent.
    private var recentAccuracy: Int? { PrepositionRoundRules.recentAccuracy(trackRounds) }

    var body: some View {
        List {
            // The sections are PrepositionHubSections.swift's, shared with Android.
            PrepositionTrackSection(track: $track).themedListRow()
            if !trackRounds.isEmpty {
                PrepositionProgressSection(
                    rounds: trackRounds.count, accuracy: recentAccuracy, trickyCount: trickyCount,
                    onDrillTricky: track == .ort ? {
                        launchDrill(
                            topic: PrepositionDrill.trickyTopic,
                            groups: Set(PrepositionCase.allCases),
                            pool: PrepositionService.trickyPrepositions(in: modelContext),
                            trickyBias: false
                        )
                    } : nil
                )
                .themedListRow()
            }
            PrepositionOptionsSection(
                questionCount: $questionCount, trickyFirst: $trickyFirst,
                includeAdvanced: $includeAdvanced, showHints: $showHints,
                pictureMode: Binding(
                    get: { modelManager.prepositionPictureMode },
                    set: { modelManager.prepositionPictureMode = $0 }
                )
            )
            .themedListRow()
            switch track {
            case .ort:
                PrepositionDrillSection(includeAdvanced: includeAdvanced) { drill in
                    launchDrill(
                        topic: drill.topic,
                        groups: drill.groups,
                        pool: PrepositionService.prepositions(groups: drill.groups, includeAdvanced: includeAdvanced)
                    )
                }
                .themedListRow()
                PrepositionBlankSection { category in
                    router.launch(.grammarMultipleChoice(category: category, showHints: showHints))
                }
                .themedListRow()
                PrepositionStudySection(includeAdvanced: includeAdvanced, matchColorCoded: $matchColorCoded) { topic, groups in
                    launchMatching(topic: topic, groups: groups)
                }
                .themedListRow()
            case .verb:
                VerbPrepositionLearnSection(reviewCounts: reviewCounts, matchColorCoded: matchColorCoded) {
                    guard let session = VerbPrepositionService.matchingSession(limit: 8, colorCoded: matchColorCoded) else {
                        errorMessage = "Not enough verb pairs for a matching round."
                        return
                    }
                    errorMessage = nil
                    router.launch(.matching(session))
                }
                .themedListRow()
                VerbPrepositionPracticeSection {
                    guard let session = VerbPrepositionService.caseSession(
                        count: questionCount, trickyFirst: trickyFirst, in: modelContext
                    ) else {
                        errorMessage = "Not enough verb pairs for a round."
                        return
                    }
                    errorMessage = nil
                    router.launch(.prepositionCase(session))
                } onFillIn: { category in
                    router.launch(.grammarMultipleChoice(category: category, showHints: showHints))
                }
                .themedListRow()
            }

            if let errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                }
                .themedListRow()
            }

            inProgressSection.themedListRow()
        }
        .themedListScreen()
        .navigationTitle("Präpositionen")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            // Once per arrival, so popping back from a drill doesn't yank the learner's pick.
            if let initialTrack, !seededTrack {
                seededTrack = true
                track = initialTrack
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showRules = true
                } label: {
                    Image(systemName: "questionmark.circle")
                }
            }
        }
        .sheet(isPresented: $showRules) {
            PrepositionRulesSheet()
        }
        .onAppear {
            reviewCounts = VerbPrepositionService.counts(in: modelContext)
        }
    }

    private var verbCount: Int { VerbPrepositionService.all().count }

    // MARK: - In Arbeit (new work, still being tuned)

    /// The newest preposition work in one place, on both tracks and in every build: the verb
    /// pairs from class and their 39 scenes, while they're still being tuned on the phone. The
    /// verb track holds the same cards and review; this is the way in from either side. Debug
    /// builds add the tuning surfaces a learner shouldn't land on.
    private var inProgressSection: some View {
        Section {
            NavigationLink {
                VerbSceneGalleryView()
            } label: {
                sourceRow(
                    "Verb-Szenen",
                    "All \(VerbPrepositionService.sceneCount) verb scenes live, question side and answer",
                    "figure.wave",
                    isLauncher: false
                )
            }

            NavigationLink {
                VerbPrepositionCardsView()
            } label: {
                sourceRow(
                    "Verb-Karten",
                    "\(verbCount) verb pairs from class, each with its scene",
                    "rectangle.stack",
                    isLauncher: false, art: .cardStack
                )
            }

            NavigationLink {
                VerbPrepositionReviewView()
            } label: {
                sourceRow("Wiederholen", reviewCounts.hubSubtitle, "arrow.triangle.2.circlepath",
                          isLauncher: false, art: .reviewQueue)
            }

            #if DEBUG
            // Every preposition scene playing its live choreography, one per page.
            NavigationLink {
                PrepositionSceneGalleryView()
            } label: {
                sourceRow(
                    "Animation Gallery",
                    "Every 3D scene live: word, meaning, motion",
                    "cube.transparent",
                    isLauncher: false
                )
            }

            // Not a preposition scene: it rides here because this is the tuning surface where
            // motion gets judged on a real device, and the figure has nowhere else to live yet.
            NavigationLink {
                FigurGalleryView()
            } label: {
                sourceRow(
                    "Figur",
                    "The Bauhaus figure assembling itself",
                    "figure.stand",
                    isLauncher: false
                )
            }

            // Also not a preposition scene. The onboarding download pitch, judged against the
            // wizard's own copy, throwaway until it is settled.
            //
            // A cover rather than a push: the real wizard is presented as a cover, with no NavBar
            // under it, so mocking it as one is the only way the geometry being judged is the
            // geometry that will ship.
            Button {
                showsTutorLab = true
            } label: {
                sourceRow(
                    "Tutor-Szene",
                    "The onboarding download pitch",
                    "shippingbox",
                    isLauncher: false
                )
            }
            .buttonStyle(.plain)
            #endif
        } header: {
            BiText("In Arbeit · In progress")
        } footer: {
            Text("New and still being tuned: the verbs from class and their scenes. These may change.")
        }
        #if DEBUG
        .fullScreenCover(isPresented: $showsTutorLab) {
            TutorSceneLabView(modelManager: modelManager, mlxService: mlxService)
        }
        #endif
    }

    // MARK: - Launch

    private func launchDrill(
        topic: String,
        groups: Set<PrepositionCase>,
        pool: [Preposition],
        trickyBias: Bool? = nil
    ) {
        guard let session = PrepositionService.session(
            topic: topic,
            pool: pool,
            count: questionCount,
            trickyFirst: trickyBias ?? trickyFirst,
            answerCases: groups,
            in: modelContext
        ) else {
            errorMessage = "Not enough prepositions in this group for a round."
            return
        }
        errorMessage = nil
        router.launch(.prepositionCase(session))
    }

    private func launchMatching(topic: String, groups: Set<PrepositionCase>) {
        guard let session = PrepositionService.matchingSession(
            topic: topic,
            groups: groups,
            includeAdvanced: includeAdvanced,
            limit: 8,
            colorCoded: matchColorCoded
        ) else {
            errorMessage = "Not enough prepositions in this group for a matching round."
            return
        }
        errorMessage = nil
        router.launch(.matching(session))
    }

    // MARK: - Shared row

    private func sourceRow(
        _ title: String, _ subtitle: String, _ icon: String, isLauncher: Bool = true,
        art: GrammarTaskArt? = nil, tint: Color? = nil
    ) -> some View {
        PrepositionHubRow(title: title, subtitle: subtitle, icon: icon, isLauncher: isLauncher, art: art, tint: tint)
    }
}

#Preview("Preposition hub · 4 themes") {
    TabView {
        ForEach(AppTheme.allCases) { theme in
            NavigationStack {
                PrepositionHubView(modelManager: MLXModelManager())
            }
            .environment(\.appTheme, theme)
            .tabItem { Text(theme.label) }
        }
    }
    .environment(ActivityRouter())
    .inMemoryModelContainer(for: [PrepositionRound.self, PrepositionStat.self, SavedDeck.self, SavedCard.self])
}
