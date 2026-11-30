@testable import DieKarteiCore
import SwiftUI

// The Grammatik path on Android, laid out as iOS's `GrammarHubView` (Üben: Weiter · Up next and
// Die vier Fälle) and `KasusUnitView` (one unit: Die Regel, Verstehen, Üben, Deine Runden). Those
// two iOS files read SwiftData and launch through iOS's router and tutor, so these are Android's
// screens; everything in them is shared: the rows (GrammarLauncherRow.swift), Verstehen
// (KasusVerstehenSection), the lesson (KasusLessonView), the drills (iOS's drill shell through
// `GrammarLaunch.grammarDrill`), and the progress and path rules (`KasusProgress`, `KasusPath`)
// over the rounds in `KasusRounds`.
//
// Not here yet (task 5.2's later steps): the stories (Lesen → Markieren → Endungen), the tutor-
// written stories, Verlauf and the round detail, the Fortschritt pane, Verwechslungs-Paare on the
// hub, „Mehr dazu“ (the preposition cards).

// MARK: - The path on the Grammar tab

@MainActor
enum KasusPathStories {
    /// No stories until Android plays them (task 5.2, step 3).
    static let playable: KasusStoryBank =
        (try? KasusStoryBank(data: Data(#"{"version":1,"stories":[]}"#.utf8))) ?? .bundled
}

/// iOS's hub sections „Weiter · Up next“ and „Die vier Fälle · The four cases“, on the Grammar
/// tab's list (its state is declared in GrammatikView.swift). Sections straight in the list: SkipUI
/// draws a Section only when the List builds it itself.
extension GrammatikView {
    /// The coach's shaky cases, as iOS's hub reads them (`LearnerMemoryService.shakyFocuses`).
    var shaky: [GrammarFocus] { CoachMemory.isOn ? coach.memory.shakyFocuses : [] }

    /// iOS's „Weiter“ pick, over what Android plays: the stories aren't here yet, so the path
    /// runs without them (the lesson, Verstehen, the Schnellrunde).
    var hero: KasusHero {
        KasusPath.next(shaky: shaky, level: settings.germanLevel, rounds: rounds.facts,
                       bank: KasusPathStories.playable, concepts: KasusConceptBank.bundled)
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
                if let session = hero.drillSession {
                    launch = .grammarDrill(session)
                } else {
                    lessonUnit = hero.unit
                }
            } label: {
                HStack(spacing: 12) {
                    if let art = heroArt(hero) {
                        GrammarTaskArtView(art: art, tint: hero.unit.color)
                    } else {
                        GrammarRowChip(symbol: hero.unit.symbol, tint: hero.unit.color, size: 44)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(heroTitle(hero))
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Text(heroSubtitle(hero))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if case .shaky(let focus) = hero.reason {
                            Label("Coach: \(GrammarCase(focus: focus)?.name ?? hero.unit.germanTitle) braucht Übung",
                                  decorativeSystemImage: "flame.fill")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                    Spacer(minLength: 8)
                    Image(systemName: { if case .lesson = hero.action { "book.pages" } else { "play.circle.fill" } }())
                        .font(.title2)
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } header: {
            Text("Weiter · Up next")
                .themedSectionHeader()
        }
    }

    /// As iOS's hub: the lesson's, a Verstehen exercise's or the Schnellrunde's task drawing.
    func heroArt(_ hero: KasusHero) -> GrammarTaskArt? {
        switch hero.action {
        case .lesson:                 KasusRoundStep.lesson.meta.art
        case .concept(let exercise):  exercise.art
        case .quickRound:             KasusRoundStep.quick.meta.art
        case .story:                  nil
        }
    }

    func heroTitle(_ hero: KasusHero) -> String {
        switch hero.action {
        case .lesson:                 "\(hero.unit.germanTitle) · Lektion"
        case .concept(let exercise):  "\(hero.unit.germanTitle) · \(exercise.germanTitle)"
        case .story, .quickRound:     "\(hero.unit.germanTitle) · Schnellrunde"
        }
    }

    func heroSubtitle(_ hero: KasusHero) -> String {
        switch hero.action {
        case .lesson:
            "Verstehen · What this case is · about 2 min"
        case .concept(let exercise):
            "Verstehen · \(exercise.englishTitle) · about \(exercise.minutes) min"
        case .story, .quickRound:
            "\(KasusRoundStep.quick.meta.roundSize) Sätze · \(hero.unit.casesInPlay.map(\.short).joined(separator: " + "))"
        }
    }

    // MARK: Die vier Fälle

    var unitsSection: some View {
        Section {
            ForEach(KasusUnit.allCases) { unit in
                NavigationLink {
                    KasusUnitView(unit: unit)
                } label: {
                    GrammarShelfRow(title: "\(waypoint(unit)) \(unit.germanTitle) · \(unit.englishRole)",
                                    subtitle: unit.exampleForms,
                                    shaky: unit.focus.map(shaky.contains) ?? false, level: unit.levelLabel) {
                        GrammarRowChip(symbol: unit.symbol, tint: unit.color)
                    } trailing: {
                        KasusUnitDots(unit: unit, progress: rounds.progress)
                    }
                }
            }
        } header: {
            Text("Die vier Fälle · The four cases")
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
                GrammarShelfRow(title: "Die Endungstabelle · The endings table",
                                subtitle: "Formen · Sinn · Takt") {
                    GrammarRowChip(symbol: "tablecells")
                }
            }
            NavigationLink {
                KasusExplainerLibraryView()
            } label: {
                GrammarShelfRow(title: "Warum dieser Fall? · Why this case?",
                                subtitle: "Explainers, memory aids, the Kasus-Check & rule sheets") {
                    GrammarRowChip(symbol: "text.magnifyingglass")
                }
            }
        } header: {
            Text("Nachschlagen · Look it up").themedSectionHeader()
        }
    }

    func waypoint(_ unit: KasusUnit) -> String {
        let marks = ["①", "②", "③", "④", "⑤"]
        guard let index = KasusUnit.allCases.firstIndex(of: unit), index < marks.count else { return "" }
        return marks[index]
    }
}

/// iOS's unit row dots: one for Verstehen (the lesson read and every offered drill played), one per
/// story (Markieren and Endungen both played) and one for the Schnellrunde.
struct KasusUnitDots: View {
    let unit: KasusUnit
    let progress: KasusProgress

    var done: [Bool] {
        [progress.verstehenDone(unit, offered: KasusConceptBank.bundled.offered(for: unit))]
            + KasusStoryBank.bundled.stories(for: unit).map { story in
                progress.isDone(storyID: story.id, unit: unit, step: .find)
                    && progress.isDone(storyID: story.id, unit: unit, step: .fill)
            } + [progress.quickRoundDone(unit)]
    }

    var body: some View {
        let done = self.done
        HStack(spacing: 3) {
            ForEach(Array(done.enumerated()), id: \.offset) { _, filled in
                Circle()
                    .strokeBorder(unit.color, lineWidth: 1.2)
                    .background(Circle().fill(filled ? unit.color : .clear))
                    .frame(width: 7, height: 7)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(done.filter { $0 }.count) of \(done.count) done")
    }
}

// MARK: - One unit

/// One case on the path, as iOS's `KasusUnitView`: the rule, Verstehen, Üben and the unit's rounds.
/// Same name as iOS's, so shared screens that open a unit (the explainers' „Weiterüben“) link here.
struct KasusUnitView: View {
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
            uebenSection.themedListRow()
            roundsSection.themedListRow()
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
                        Label("Lektion · Understand this case", decorativeSystemImage: "lightbulb")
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
                Text("Die Regel · The rule")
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
                                   title: "\(kind.meta.germanTitle) · \(kind.meta.englishTitle)",
                                   subtitle: rowDetail(kind))
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("Üben · Practice")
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

    @ViewBuilder
    var roundsSection: some View {
        let played = rounds.listed(unit)
        if !played.isEmpty {
            Section {
                ForEach(Array(played.prefix(3).enumerated()), id: \.offset) { _, round in
                    KasusRoundLine(round: round)
                }
            } header: {
                Text("Deine Runden · Your rounds")
                    .themedSectionHeader()
            } footer: {
                if played.count > 3 {
                    Text("\(played.count) rounds in all. The full history comes with Verlauf.")
                }
            }
        }
    }
}

/// One played round in „Deine Runden“: the exercise, when, and the first tries (iOS's
/// `KasusRoundRow` without the per-case bars and the detail screen, which come with Verlauf).
struct KasusRoundLine: View {
    let round: KasusRoundRecord

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(round.stepLabel)
                    .font(.subheadline)
                    .fontWeight(.medium)
                Text(round.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text("\(round.firstTryCount) / \(round.askedCount)")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }
}
