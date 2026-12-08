@testable import DieKarteiCore
import SwiftUI

/// The Grammar tab: the Kasus path as iOS's hub has it (KasusPathViews.swift), then the drills
/// that need no language model and the look-up rows. The der/die/das game, the Kasus drills and
/// the preposition drill are iOS's own views (linked), launched full screen as iOS launches them.
struct GrammatikView: View {
    /// The label language (Settings ▸ Appearance ▸ Labels): read here so the labels redraw when it changes.
    @AppStorage(LabelLanguage.defaultsKey) var labelMode: LabelLanguage = LabelLanguage.fallback
    @State var launch: GrammarLaunch?
    // The Kasus path's (KasusPathViews.swift).
    @State var rounds = KasusRounds.shared
    @State var settings = LearnerSettings.shared
    @State var coach = CoachMemory.shared
    /// The hero's „Lektion“, a sheet as on iOS.
    @State var lessonUnit: KasusUnit?
    /// The exercise the lesson's Üben asked for, launched once the sheet has gone.
    @State var pendingConcept: GrammarDrillSession?
    /// Die 18 Regeln, a sheet as in iOS's Artikel room.
    @State var showArticleRules = false
    /// Off = „Üben“ (the path and the rooms), on = „Fortschritt“ (what the rounds add up to). iOS's
    /// key, device-local.
    @AppStorage("grammar.showProgress") var showsProgress = false

    var body: some View {
        List {
            // The mode picker as the list's first row: a segmented picker above a List draws blank.
            Section {
                Picker("Grammar mode", selection: $showsProgress) {
                    // As iOS: "Lernen · Statistik", not "Üben · Fortschritt": those name a tab and a screen.
                    Text("Lernen").tag(false)
                    Text("Statistik").tag(true)
                }
                .pickerStyle(.segmented)
            }
            .listRowBackground(Color.clear)
            if showsProgress {
                progressSections
            } else {
                uebenSections
            }
        }
        .biNavigationTitle("Grammatik · Grammar")
        .sheet(item: $lessonUnit, onDismiss: launchPendingConcept) { unit in
            lessonSheet(unit)
        }
        .sheet(isPresented: $showArticleRules) { ArticleRulesSheet() }
        .grammarLaunchCover($launch)
    }

    /// iOS's `GrammarProgressPane`: its sections (GrammarProgressSections.swift, linked) over the
    /// rounds on this phone.
    @ViewBuilder
    var progressSections: some View {
        let progress = GrammarProgress(kasus: rounds.facts, articles: ArticleHistory.shared.rounds,
                                       prepositions: PrepositionHistory.shared.rounds)
        if progress.rounds == 0 {
            GrammarProgressEmptySection()
        } else {
            GrammarDaysSection(progress: progress)
            GrammarExercisesSection(progress: progress)
            GrammarCaseSection(progress: progress)
        }
        GrammarHistoryRowSection(latest: GrammarHistoryEntry.androidLatest)
    }

    @ViewBuilder
    var uebenSections: some View {
            heroSection.themedListRow()
            confusionSection.themedListRow()
            unitsSection.themedListRow()
            Section("Artikel & Fälle") {
                // iOS's Artikel room pushes the game's setup screen (sources, options, progress).
                NavigationLink {
                    ArticleGameSetupView()
                } label: {
                    GrammarTaskRow(icon: .art(.labelOneWord), title: "Der · Die · Das",
                                   subtitle: "Every noun's gender", tail: .none,
                                   shaky: shaky.contains(.artikel), level: "A1")
                }
                tabelleRow
                articleRulesRow
                praepositionenRow
            }
            Section("Verben") {
                NavigationLink("Perfekt: haben oder sein?") { PerfektView() }
            }
            nachschlagenSection.themedListRow()
    }

    /// iOS's Artikel room rows (`GrammarBereichView.drillRow` and `sheetRow`): Die Tabelle pushes
    /// its setup screen (iOS's own, linked), which starts the round through `ActivityRouter`.
    var tabelleRow: some View {
        let kind = KasusDrillKind.tabelle
        return NavigationLink {
            TabelleSetupView(kind: kind)
        } label: {
            GrammarTaskRow(icon: .art(kind.meta.art),
                           title: BilingualLabel.text(de: kind.meta.germanTitle, en: kind.meta.englishTitle, mode: labelMode),
                           subtitle: "\(kind.meta.blurb) · about \(kind.meta.minutes) min",
                           done: rounds.progress.drillDone(kind.step, topicKey: KasusUnit.alleFaelle.rawValue),
                           tail: .play)
        }
    }

    /// iOS's hub row for the Präpositionen area (`GrammarHubView`'s „Weitere Bereiche“), with its
    /// still of the auf scene.
    var praepositionenRow: some View {
        let area = GrammarArea.praepositionen
        return NavigationLink {
            PraepositionenHubView()
        } label: {
            GrammarShelfRow(title: area.germanTitle, subtitle: area.englishRole,
                            shaky: area.isShaky(shaky), level: area.levelLabel) {
                if let image = PrepositionScene.image(for: "auf", state: "dat") {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .accessibilityHidden(true)
                } else {
                    GrammarRowChip(symbol: area.symbol)
                }
            }
        }
    }

    var articleRulesRow: some View {
        Button {
            showArticleRules = true
        } label: {
            GrammarShelfRow(title: BilingualLabel.text("Die 18 Regeln · The gender patterns", mode: labelMode),
                            subtitle: "How far each ending can be trusted") {
                GrammarRowChip(symbol: "list.bullet.rectangle")
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Präpositionen

/// The Präpositionen hub, as iOS's `PrepositionHubView`: its own sections (PrepositionHubSections
/// .swift, linked), fed from Android's stores (`PrepositionHistory`, `VerbReviewStore`), with the
/// matching rounds on iOS's Card Matching board. The scenes are iOS's stills (no live 3D yet, task
/// 9.x). Left out on Android: the In Arbeit section (a scene gallery for tuning the live scenes).
struct PraepositionenHubView: View {
    @State var launch: GrammarLaunch?
    @State var showRules = false
    @State var errorMessage: String?
    @State var history = PrepositionHistory.shared
    /// The verb box's counts for the Wiederholen row, read on appear (and so again on the way back
    /// from a review), as iOS reads them.
    @State var reviewCounts = VerbPrepositionService.boxCounts([CardRecord]())

    @AppStorage("prepositions.questionCount") var questionCount = 10
    @AppStorage("prepositions.trickyFirst") var trickyFirst = true
    @AppStorage("prepositions.includeAdvanced") var includeAdvanced = false
    @AppStorage("prepositions.showHints") var showHints = false
    @AppStorage("prepositions.matchColorCoded") var matchColorCoded = true
    /// Remembered, as on iOS.
    @AppStorage("prepositions.track") var track: PrepositionTrack = .ort
    /// iOS's Pictures option (`MLXModelManager.prepositionPictureMode`, the same key).
    @AppStorage(PrepositionPictureMode.defaultsKey) var pictureMode: PrepositionPictureMode = .on

    var body: some View {
        let trackRounds = history.rounds(track)
        List {
            PrepositionTrackSection(track: $track).themedListRow()
            if !trackRounds.isEmpty {
                PrepositionProgressSection(
                    rounds: trackRounds.count,
                    accuracy: PrepositionRoundRules.recentAccuracy(trackRounds),
                    trickyCount: history.trickyCount(track),
                    onDrillTricky: track == .ort ? {
                        start(GrammarLaunch.trickyPrepositionRound(),
                              orSay: "Not enough prepositions in this group for a round.")
                    } : nil
                )
                .themedListRow()
            }
            PrepositionOptionsSection(questionCount: $questionCount, trickyFirst: $trickyFirst,
                                      includeAdvanced: $includeAdvanced, showHints: $showHints,
                                      pictureMode: $pictureMode)
                .themedListRow()
            switch track {
            case .ort:
                PrepositionDrillSection(includeAdvanced: includeAdvanced) { drill in
                    start(GrammarLaunch.prepositionRound(drill),
                          orSay: "Not enough prepositions in this group for a round.")
                }
                .themedListRow()
                PrepositionBlankSection { category in
                    launch = .multipleChoice(category, showHints: showHints)
                }
                .themedListRow()
                PrepositionStudySection(includeAdvanced: includeAdvanced, matchColorCoded: $matchColorCoded) { topic, groups in
                    start(PrepositionService.matchingSession(topic: topic, groups: groups, includeAdvanced: includeAdvanced,
                                                             limit: 8, colorCoded: matchColorCoded).map(GrammarLaunch.matching),
                          orSay: "Not enough prepositions in this group for a matching round.")
                }
                .themedListRow()
            case .verb:
                VerbPrepositionLearnSection(reviewCounts: reviewCounts, matchColorCoded: matchColorCoded) {
                    start(VerbPrepositionService.matchingSession(limit: 8, colorCoded: matchColorCoded).map(GrammarLaunch.matching),
                          orSay: "Not enough verb pairs for a matching round.")
                }
                .themedListRow()
                VerbPrepositionPracticeSection {
                    start(GrammarLaunch.verbPrepositionRound(), orSay: "Not enough verb pairs for a round.")
                } onFillIn: { category in
                    launch = .multipleChoice(category, showHints: showHints)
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
        .navigationTitle("Präpositionen")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showRules = true } label: {
                    Image(systemName: "questionmark.circle").spokenAs("Prepositions & cases")
                }
            }
        }
        .sheet(isPresented: $showRules) { PrepositionRulesSheet() }
        .grammarLaunchCover($launch)
        .onAppear { reviewCounts = VerbReviewStore.shared.counts() }
    }

    func start(_ round: GrammarLaunch?, orSay message: String) {
        launch = round
        errorMessage = round == nil ? message : nil
    }
}

/// A row of answer buttons that colour themselves once the round is answered.
struct AnswerButtons: View {
    let options: [String]
    let correct: String
    @Binding var picked: String?
    var tint: (String) -> Color = { _ in Color.accentColor }

    var body: some View {
        HStack(spacing: 10) {
            ForEach(options, id: \.self) { option in
                Button {
                    if picked == nil { picked = option }
                } label: {
                    Text(option)
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .tint(color(for: option))
            }
        }
    }

    func color(for option: String) -> Color {
        guard let picked else { return tint(option) }
        if option == correct { return Color.green }
        if option == picked { return Color.red }
        return Color.gray
    }
}

/// The running score line shared by the drills.
struct ScoreLine: View {
    let done: Int
    let right: Int
    let total: Int

    var body: some View {
        Text("\(min(done + 1, total)) von \(total) · richtig: \(right)")
            .font(.footnote)
            .foregroundStyle(.secondary)
    }
}

// MARK: - Perfekt

/// haben or sein, then the Partizip II: the past_tense_verbs.json list the iOS Perfekt drill uses.
struct PerfektView: View {
    @State var level = PastTenseLevel.a1
    @State var round: [PastTenseVerbEntry] = []
    /// Logged when the round is done, as iOS logs its grammar rounds.
    @State var studyRound = StudyRound { .grammar($0) }
    @State var index = 0
    @State var right = 0
    @State var picked: String?

    var body: some View {
        VStack(spacing: 20) {
            Picker("Niveau", selection: $level) {
                ForEach(PastTenseLevel.allCases) { level in
                    Text(level.rawValue).tag(level)
                }
            }
            .pickerStyle(.segmented)
            if index < round.count {
                let verb = round[index]
                ScoreLine(done: index, right: right, total: round.count)
                Spacer()
                Text(verb.infinitive).font(.largeTitle)
                Text(verb.translation).foregroundStyle(.secondary)
                Spacer()
                AnswerButtons(options: ["haben", "sein"], correct: verb.auxiliary, picked: $picked)
                if let picked {
                    VStack(spacing: 8) {
                        Text("er \(verb.auxiliary == "sein" ? "ist" : "hat") \(verb.pastParticiple)")
                            .font(.title2)
                        if let example = verb.example, verb.exampleSource == "tatoeba" {
                            Text(example).font(.footnote)
                        }
                        Button("Weiter") {
                            if picked == verb.auxiliary { right += 1 }
                            self.picked = nil
                            studyRound.add()
                            if index + 1 == round.count { studyRound.finish() }
                            index += 1
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .multilineTextAlignment(.center)
                }
            } else {
                Spacer()
                Text("\(right) von \(round.count) richtig").font(.title2)
                Button("Neue Runde") { newRound() }.buttonStyle(.borderedProminent)
                Spacer()
            }
        }
        .padding()
        .navigationTitle("Perfekt")
        .onAppear { if round.isEmpty { newRound() } }
        .onChange(of: level) { _, _ in newRound() }
    }

    func newRound() {
        studyRound.start()
        round = Array(PastTenseVerbService.entries(for: level).shuffled().prefix(12))
        index = 0
        right = 0
        picked = nil
    }
}
