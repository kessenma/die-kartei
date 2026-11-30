@testable import DieKarteiCore
import SwiftUI

/// The Grammar tab: the Kasus path as iOS's hub has it (KasusPathViews.swift), then the drills
/// that need no language model and the look-up rows. The der/die/das game, the Kasus drills and
/// the preposition drill are iOS's own views (linked), launched full screen as iOS launches them.
struct GrammatikView: View {
    @AppStorage("level") var levelRaw = GoetheLevel.a1.rawValue
    @State var launch: GrammarLaunch?
    // The Kasus path's (KasusPathViews.swift).
    @State var rounds = KasusRounds.shared
    @State var settings = LearnerSettings.shared
    @State var coach = CoachMemory.shared
    /// The hero's „Lektion“, a sheet as on iOS.
    @State var lessonUnit: KasusUnit?
    /// The exercise the lesson's Üben asked for, launched once the sheet has gone.
    @State var pendingConcept: GrammarDrillSession?

    var level: GoetheLevel { GoetheLevel(rawValue: levelRaw) ?? .a1 }

    var body: some View {
        List {
            heroSection.themedListRow()
            unitsSection.themedListRow()
            Section("Artikel & Fälle") {
                Button {
                    launch = GrammarLaunch.articleRound(level: level)
                } label: {
                    GrammarLaunchRow(title: "Der · Die · Das", subtitle: "Every noun's gender · Goethe \(level.rawValue)")
                }
                .buttonStyle(.plain)
                NavigationLink("Präpositionen") { PraepositionenHubView() }
            }
            Section("Verben") {
                NavigationLink("Perfekt: haben oder sein?") { PerfektView() }
            }
            nachschlagenSection.themedListRow()
        }
        .navigationTitle("Grammatik · Grammar")
        .sheet(item: $lessonUnit, onDismiss: launchPendingConcept) { unit in
            lessonSheet(unit)
        }
        .grammarLaunchCover($launch)
    }
}

/// A row that starts a round on tap: it ends in a play glyph rather than a chevron, as iOS's
/// launcher rows do, so it doesn't look like a push.
struct GrammarLaunchRow: View {
    let title: String
    let subtitle: String

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "play.fill")
                .font(.caption)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
    }
}

// MARK: - Präpositionen

/// The Präpositionen hub's Ort & Zeit track, as iOS's `PrepositionHubView`: the three Kasus drill
/// rounds, the four Fill in the Blank sets and the rules sheet. iOS's progress, options, cards,
/// matching and the Verb + Präposition track come with task 5.4.
struct PraepositionenHubView: View {
    @State var launch: GrammarLaunch?
    @State var showRules = false
    @State var errorMessage: String?
    @AppStorage("prepositions.showHints") var showHints = false
    @AppStorage("prepositions.includeAdvanced") var includeAdvanced = false

    /// The bundled fill-in-the-blank sets that belong to prepositions (iOS's `blankCategories`).
    var blankCategories: [GrammarCategory] {
        GrammarExerciseService.loadCategories().filter {
            $0.grammaticalCase == GrammarFocus.praepositionen.rawValue
                || $0.grammaticalCase == GrammarFocus.wechselpraepositionen.rawValue
        }
    }

    func poolCount(_ groups: Set<PrepositionCase>) -> Int {
        PrepositionService.prepositions(groups: groups, includeAdvanced: includeAdvanced).count
    }

    func subtitle(_ drill: PrepositionDrill) -> String {
        switch drill {
        case .all: "\(poolCount(drill.groups)) prepositions across all four groups"
        case .akkusativOrDativ: "Just the fixed-case ones — the everyday confusion"
        case .fixedOrTwoWay: "Spot the ten that switch between Akkusativ and Dativ"
        }
    }

    var body: some View {
        List {
            Section {
                drillRow(.all)
                drillRow(.akkusativOrDativ)
                drillRow(.fixedOrTwoWay)
            } header: {
                Text("Kasus Drill")
            } footer: {
                Text("A preposition, four cases, one tap. Miss one and it shows you the case with a worked example.")
            }
            Section {
                ForEach(blankCategories) { category in
                    Button {
                        launch = .multipleChoice(category, showHints: showHints)
                    } label: {
                        GrammarLaunchRow(title: category.title,
                                         subtitle: "\(category.subtitle) · \(category.exercises.count) exercises")
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("Fill in the Blank")
            } footer: {
                Text("The sentence decides: Wohin or Wo, which preposition fits, and when to use the short forms.")
            }
            if let errorMessage {
                Section {
                    Text(errorMessage).foregroundStyle(.secondary)
                }
            }
        }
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
    }

    func drillRow(_ drill: PrepositionDrill) -> some View {
        Button {
            launch = GrammarLaunch.prepositionRound(drill)
            errorMessage = launch == nil ? "Not enough prepositions in this group for a round." : nil
        } label: {
            GrammarLaunchRow(title: drill.title, subtitle: subtitle(drill))
        }
        .buttonStyle(.plain)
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
