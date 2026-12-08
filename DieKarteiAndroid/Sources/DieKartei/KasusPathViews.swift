@testable import DieKarteiCore
import SwiftUI

// The Grammatik path on Android, laid out as iOS's `GrammarHubView` (Üben: Weiter · Up next,
// Dein Verwechslungs-Paar, Die vier Fälle) and `KasusUnitView` (one unit: Die Regel, Verstehen,
// Geschichten, Üben, Deine Runden). Those two iOS files read SwiftData and launch through iOS's
// router and tutor, so these are Android's screens; everything in them is shared: the rows
// (GrammarLauncherRow.swift, KasusHubRows.swift), Verstehen (KasusVerstehenSection), the lesson
// (KasusLessonView), the story player (KasusStoryView), the drills (iOS's drill shell through
// `GrammarLaunch.grammarDrill`), the confusion card, and the progress and path rules
// (`KasusProgress`, `KasusPath`, `KasusConfusion`) over the rounds in `KasusRounds`.
//
// Not here yet (task 5.2's notes): the tutor-written stories.

// MARK: - The path on the Grammar tab

/// iOS's hub sections „Weiter · Up next“ and „Die vier Fälle · The four cases“, on the Grammar
/// tab's list (its state is declared in GrammatikView.swift). Sections straight in the list: SkipUI
/// draws a Section only when the List builds it itself.
extension GrammatikView {
    /// The coach's shaky cases, as iOS's hub reads them (`LearnerMemoryService.shakyFocuses`).
    var shaky: [GrammarFocus] { CoachMemory.isOn ? coach.memory.shakyFocuses : [] }

    /// iOS's „Weiter“ pick: a shaky case's story, an unplayed story, the first unfinished step,
    /// or the story played longest ago (`KasusPath.next`).
    var hero: KasusHero {
        KasusPath.next(shaky: shaky, level: settings.germanLevel, rounds: rounds.facts,
                       bank: KasusStoryBank.bundled, concepts: KasusConceptBank.bundled)
    }

    func lessonSheet(_ unit: KasusUnit) -> some View {
        KasusLessonView(
            unit: unit,
            onRead: { seconds in rounds.lessonRead(unit, seconds: seconds) },
            onPractice: {
                pendingConcept = GrammarDrillSession(kind: .roles, topic: .kasus(unit))
                lessonUnit = nil
            }
        )
    }

    func launchPendingConcept() {
        guard let session = pendingConcept else { return }
        pendingConcept = nil
        launch = .grammarDrill(session)
    }

    // MARK: Weiter · Up next

    var heroSection: some View {
        let hero = hero
        return Section {
            Button {
                if let session = hero.storySession {
                    launch = .kasusStory(session)
                } else if let session = hero.drillSession {
                    launch = .grammarDrill(session)
                } else {
                    lessonUnit = hero.unit
                }
            } label: {
                KasusHeroRow(hero: hero)
            }
            .buttonStyle(.plain)
        } header: {
            BiText("Weiter · Up next")
                .themedSectionHeader()
        }
    }

    // MARK: Dein Verwechslungs-Paar

    /// The two forms mixed up most, once one pair stands out (`KasusConfusion`), as on iOS.
    @ViewBuilder
    var confusionSection: some View {
        if let pair = KasusConfusion.standout(rounds: rounds.facts), let session = KasusConfusion.drill(for: pair) {
            Section {
                KasusConfusionCard(pair: pair, session: session) {
                    launch = .grammarDrill(session)
                }
            } header: {
                BiText("Dein Verwechslungs-Paar · Your mix-up")
                    .themedSectionHeader()
            }
        }
    }

    // MARK: Die vier Fälle

    var unitsSection: some View {
        Section {
            ForEach(KasusUnit.allCases) { unit in
                NavigationLink {
                    KasusUnitView(unit: unit)
                } label: {
                    GrammarShelfRow(title: GrammarShelfText.title(unit),
                                    subtitle: GrammarShelfText.subtitle(unit),
                                    shaky: unit.focus.map(shaky.contains) ?? false, level: unit.levelLabel) {
                        GrammarRowChip(symbol: unit.symbol, tint: unit.color)
                    } trailing: {
                        KasusUnitDots(unit: unit, progress: rounds.progress)
                    }
                }
            }
        } header: {
            BiText("Die vier Fälle · The four cases")
                .themedSectionHeader()
        } footer: {
            Text("Go top to bottom or jump in anywhere. The levels are a guide, not a gate.")
        }
    }

    /// iOS's „Nachschlagen · Look it up“: the endings table, then the explainers' library.
    var nachschlagenSection: some View {
        Section {
            NavigationLink {
                CaseEndingsView()
            } label: {
                GrammarShelfRow(title: BilingualLabel.text("Die Endungstabelle · The endings table", mode: labelMode),
                                subtitle: "Formen · Sinn · Takt") {
                    GrammarRowChip(symbol: "tablecells")
                }
            }
            NavigationLink {
                KasusExplainerLibraryView()
            } label: {
                GrammarShelfRow(title: BilingualLabel.text("Warum dieser Fall? · Why this case?", mode: labelMode),
                                subtitle: "Explainers, memory aids, the Kasus-Check & rule sheets") {
                    GrammarRowChip(symbol: "text.magnifyingglass")
                }
            }
        } header: {
            BiSectionHeader("Nachschlagen · Look it up")
        }
    }
}

// MARK: - One unit

/// One case on the path, as iOS's `KasusUnitView`: the rule, Verstehen, the stories, Üben, the
/// unit's rounds and „Mehr dazu“.
/// Same name as iOS's, so shared screens that open a unit (the explainers' „Weiterüben“) link here.
struct KasusUnitView: View {
    /// The label language (Settings ▸ Appearance ▸ Labels): read here so the labels redraw when it changes.
    @AppStorage(LabelLanguage.defaultsKey) var labelMode: LabelLanguage = LabelLanguage.fallback
    let unit: KasusUnit

    @Environment(\.appTheme) var appTheme
    @State var rounds = KasusRounds.shared
    @State var launch: GrammarLaunch?
    /// Nil until the rule is opened or closed by hand: open until the unit's first round.
    @State var ruleExpandedChoice: Bool?
    @State var showKasusCheck = false
    @State var showLesson = false
    @State var pendingConcept: GrammarDrillSession?

    init(unit: KasusUnit) {
        self.unit = unit
    }

    var body: some View {
        List {
            headerSection.themedListRow()
            ruleSection.themedListRow()
            verstehenSection.themedListRow()
            KasusStoriesSection(unit: unit, progress: rounds.progress) { session in
                launch = .kasusStory(session)
            }
            uebenSection.themedListRow()
            roundsSection.themedListRow()
            KasusMoreSection(unit: unit, articles: AnyView(ArticleGameSetupView()))
                .themedListRow()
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
                onRead: { seconds in rounds.lessonRead(unit, seconds: seconds) },
                onPractice: {
                    pendingConcept = GrammarDrillSession(kind: .roles, topic: .kasus(unit))
                    showLesson = false
                }
            )
        }
        .grammarLaunchCover($launch)
    }

    // MARK: Header

    var headerSection: some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: unit.symbol)
                    .font(.title2)
                    .foregroundStyle(unit.color)
                    .frame(width: 44, height: 44)
                    .background(unit.color.opacity(0.12), in: RoundedRectangle(cornerRadius: appTheme.innerRadius(10), style: .continuous))
                    .accessibilityHidden(true)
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

    // MARK: Die Regel

    var hasPlayedUnit: Bool {
        rounds.rounds.contains { $0.unitRaw == unit.rawValue && !$0.isLessonRound }
    }

    var isRuleExpanded: Binding<Bool> {
        Binding(
            get: { ruleExpandedChoice ?? !hasPlayedUnit },
            set: { ruleExpandedChoice = $0 }
        )
    }

    var ruleSection: some View {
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
                        Label(BilingualLabel.text("Lektion · Understand this case", mode: labelMode), decorativeSystemImage: "lightbulb")
                            .font(.subheadline.weight(.medium))
                    }
                    .buttonStyle(.borderless)
                    Button {
                        showKasusCheck = true
                    } label: {
                        Label("Der Kasus-Check", decorativeSystemImage: "questionmark.circle")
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

    // MARK: Verstehen

    var verstehenSection: some View {
        KasusVerstehenSection(
            unit: unit,
            progress: rounds.progress,
            offered: KasusConceptBank.bundled.offered(for: unit),
            extra: GrammarTopic.kasus(unit).exercises().filter { $0.meta.placement == .verstehen && KasusConceptExercise(step: $0.step) == nil },
            onLesson: { showLesson = true },
            onExercise: { exercise in
                launch = .grammarDrill(GrammarDrillSession(kind: exercise.kind, topic: .kasus(unit)))
            },
            onDrill: { kind in
                launch = .grammarDrill(GrammarDrillSession(kind: kind, topic: .kasus(unit)))
            }
        )
    }

    func launchPendingConcept() {
        guard let session = pendingConcept else { return }
        pendingConcept = nil
        launch = .grammarDrill(session)
    }

    // MARK: Üben

    /// The endings drills the registry files under Üben for this unit (Schnellrunde, Bau das
    /// Wort, Dativ-Verben once the Dativ is in play, Blitzrunde).
    var uebenKinds: [KasusDrillKind] {
        GrammarTopic.kasus(unit).exercises().filter { $0.meta.placement == .ueben }
    }

    var uebenSection: some View {
        Section {
            ForEach(uebenKinds) { kind in
                Button {
                    launch = .grammarDrill(drillSession(kind))
                } label: {
                    GrammarTaskRow(icon: .art(kind.meta.art),
                                   title: BilingualLabel.text(de: kind.meta.germanTitle, en: kind.meta.englishTitle, mode: labelMode),
                                   subtitle: rowDetail(kind))
                }
                .buttonStyle(.plain)
            }
        } header: {
            BiText("Üben · Practice")
                .themedSectionHeader()
        } footer: {
            Text("Pick the article that fits the sentence, or in Bau das Wort just its ending. Every miss shows which case it is and why; the Blitzrunde saves the misses for the end.")
        }
    }

    func rowDetail(_ kind: KasusDrillKind) -> String {
        switch kind {
        case .quick:
            return "\(KasusRoundStep.quick.meta.roundSize) Sätze · \(unit.casesInPlay.map(\.short).joined(separator: " + "))"
        case .blitz:
            let best = blitzBest.map { " · best \($0)" } ?? ""
            return "\(EndingsConfig.blitzSeconds) seconds, as many as you can\(best)"
        default:
            return kind.meta.blurb
        }
    }

    /// The Blitzrunde's personal best here: the most right answers in one round.
    var blitzBest: Int? {
        let id = KasusRoundStep.blitz.roundID(topicKey: unit.rawValue)
        return rounds.rounds.filter { $0.storyID == id && $0.unitRaw == unit.rawValue }.map(\.firstTryCount).max()
    }

    func drillSession(_ kind: KasusDrillKind) -> GrammarDrillSession {
        var session = GrammarDrillSession(kind: kind, topic: .kasus(unit))
        if kind == .blitz { session.personalBest = blitzBest }
        return session
    }

    // MARK: Deine Runden

    /// iOS's „Deine Runden“: the unit's last three rounds (iOS's rows, a tap opens the round), and
    /// all of them in Verlauf.
    @ViewBuilder
    var roundsSection: some View {
        let played = rounds.listed(unit)
        if !played.isEmpty {
            Section {
                ForEach(played.prefix(3), id: \.key) { round in
                    NavigationLink {
                        KasusRoundDetailView(round: round)
                    } label: {
                        KasusRoundRow(round: round, showsUnit: false)
                    }
                }
                NavigationLink {
                    KasusHistoryView(unit: unit)
                } label: {
                    Text(played.count > 3 ? BilingualLabel.text(de: "Alle anzeigen", en: "All \(played.count)", mode: labelMode) : BilingualLabel.text("Alle anzeigen · Show all", mode: labelMode))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.tint)
                }
            } header: {
                BiText("Deine Runden · Your rounds")
                    .themedSectionHeader()
            }
        }
    }
}

