//
//  PrepositionHubSections.swift
//  german-ai-flashcards
//
//  The Präpositionen hub's sections, apart from the screen that owns the history and launches the
//  rounds: the track picker, Your Progress, Options, the Kasus drills, Fill in the Blank, Learn &
//  Warm Up, and the Verb + Präposition track's Lernen and Üben. Each app's `PrepositionHubView`
//  reads its own store and hands these the numbers and the launch actions, so the hub looks and
//  reads the same on iOS and Android (this file is compiled into both).
//

import SwiftUI

// MARK: - The row

/// A hub row. `isLauncher` rows start a round on tap, so they end in a play glyph rather than a
/// chevron — the hub mixes them with plain navigation rows, and the two shouldn't look alike.
///
/// `art` gives the row its task drawing. These exercises have no `KasusDrillMeta` to read, so
/// the drawing is named here; the ones with no honest task shape (the scene galleries, the
/// tuning surfaces) pass none and keep the `icon` chip.
struct PrepositionHubRow: View {
    let title: String
    let subtitle: String
    let icon: String
    var isLauncher = true
    var art: GrammarTaskArt? = nil
    var tint: Color? = nil

    var body: some View {
        GrammarTaskRow(icon: art.map(GrammarTaskRow.Icon.art) ?? .symbol(icon),
                       title: title, subtitle: subtitle,
                       tail: isLauncher ? .play : .none, tint: tint)
    }
}

// MARK: - Track

struct PrepositionTrackSection: View {
    @Binding var track: PrepositionTrack

    var body: some View {
        Section {
            Picker("Track", selection: $track) {
                ForEach(PrepositionTrack.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
        } footer: {
            switch track {
            case .ort:
                Text("The preposition decides the case. Two-way ones switch: Wohin? Akkusativ, Wo? Dativ.")
            case .verb:
                Text("The verb decides the case, moving or not: warten auf + Akkusativ, Angst haben vor + Dativ.")
            }
        }
    }
}

// MARK: - Progress

struct PrepositionProgressSection: View {
    /// Rounds played on the track on screen.
    let rounds: Int
    /// First-try accuracy over the last ten (`PrepositionRoundRules.recentAccuracy`).
    let accuracy: Int?
    let trickyCount: Int
    /// The tricky round, offered once there are enough for one. Nil hides it (the verb track).
    var onDrillTricky: (() -> Void)? = nil

    var body: some View {
        Section {
            HStack(spacing: 0) {
                progressStat("\(rounds)", rounds == 1 ? "round" : "rounds")
                if let accuracy {
                    Divider().padding(.vertical, 6)
                    progressStat("\(accuracy)%", "first-try, last 10")
                }
                Divider().padding(.vertical, 6)
                progressStat("\(trickyCount)", trickyCount == 1 ? "tricky one" : "tricky ones")
            }

            if let onDrillTricky, trickyCount >= PrepositionService.minQuestions {
                Button {
                    onDrillTricky()
                } label: {
                    Label(
                        "Drill the ones you keep missing",
                        decorativeSystemImage: "exclamationmark.arrow.trianglehead.2.clockwise.rotate.90"
                    )
                    .font(.subheadline)
                }
            }
        } header: {
            Text("Your Progress")
        }
    }

    func progressStat(_ value: String, _ caption: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.headline.monospacedDigit())
            Text(caption)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Round options

/// Collapsed by default: expanded, this card fills the screen and pushes every launcher below
/// the fold, which leaves the hub looking like a setup form with no way to start.
struct PrepositionOptionsSection: View {
    @Binding var questionCount: Int
    @Binding var trickyFirst: Bool
    @Binding var includeAdvanced: Bool
    @Binding var showHints: Bool
    /// The scene setting. Nil where the app has no scenes to show.
    var pictureMode: Binding<PrepositionPictureMode>? = nil

    @State var isOptionsExpanded = false

    static let questionCountOptions = [5, 10, 15, 20]

    /// One-line recap of the current setup, shown while the options group is collapsed.
    var optionsSummary: String {
        var parts = ["\(questionCount) per round"]
        if trickyFirst { parts.append("tricky ones first") }
        if includeAdvanced { parts.append("formal Genitiv") }
        if let pictureMode { parts.append(pictureMode.wrappedValue.label.lowercased()) }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        Section {
            DisclosureGroup(isExpanded: $isOptionsExpanded) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Prepositions per round")
                    Picker("Prepositions per round", selection: $questionCount) {
                        ForEach(Self.questionCountOptions, id: \.self) { n in
                            Text("\(n)").tag(n)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(.vertical, 4)

                Toggle("Bring back tricky ones", isOn: $trickyFirst)
                Toggle("Include formal Genitiv prepositions", isOn: $includeAdvanced)
                Toggle("Show hints in fill-in-the-blank", isOn: $showHints)

                if let pictureMode {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Pictures")
                        Picker("Pictures", selection: pictureMode) {
                            ForEach(PrepositionPictureMode.allCases) { mode in
                                Text(mode.label).tag(mode)
                            }
                        }
                        #if os(Android)
                        // Material's segmented control wraps these labels onto two lines.
                        .pickerStyle(.menu)
                        #else
                        .pickerStyle(.segmented)
                        #endif
                        Text(pictureMode.wrappedValue.explanation)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Options")
                    Text(optionsSummary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } footer: {
            if isOptionsExpanded {
                Text("Formal adds innerhalb, jenseits, oberhalb and friends: Genitiv-only prepositions you'll meet in writing rather than in conversation.")
            }
        }
    }
}

// MARK: - Kasus drill

struct PrepositionDrillSection: View {
    let includeAdvanced: Bool
    let onDrill: (PrepositionDrill) -> Void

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

    func icon(_ drill: PrepositionDrill) -> String {
        switch drill {
        case .all: "square.stack.3d.up"
        case .akkusativOrDativ: "arrow.left.arrow.right"
        case .fixedOrTwoWay: "arrow.triangle.branch"
        }
    }

    var body: some View {
        Section {
            drillRow(.all)
            drillRow(.akkusativOrDativ)
            drillRow(.fixedOrTwoWay)
        } header: {
            Text("Kasus Drill")
        } footer: {
            Text("A preposition, four cases, one tap. Miss one and it shows you the case with a worked example.")
        }
    }

    func drillRow(_ drill: PrepositionDrill) -> some View {
        Button {
            onDrill(drill)
        } label: {
            PrepositionHubRow(title: drill.title, subtitle: subtitle(drill), icon: icon(drill),
                              art: .labelOneWord,
                              tint: drill == .fixedOrTwoWay ? CasePalette.wechsel : nil)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Fill in the blank

struct PrepositionBlankSection: View {
    let onBlank: (GrammarCategory) -> Void

    /// The bundled fill-in-the-blank sets that belong to prepositions.
    var blankCategories: [GrammarCategory] {
        GrammarExerciseService.loadCategories().filter {
            $0.grammaticalCase == GrammarFocus.praepositionen.rawValue
                || $0.grammaticalCase == GrammarFocus.wechselpraepositionen.rawValue
        }
    }

    var body: some View {
        Section {
            ForEach(blankCategories) { category in
                Button {
                    onBlank(category)
                } label: {
                    PrepositionHubRow(title: category.title,
                                      subtitle: "\(category.subtitle) · \(category.exercises.count) exercises",
                                      icon: "text.insert", art: .wordGap)
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("Fill in the Blank")
        } footer: {
            Text("The sentence decides: Wohin or Wo, which preposition fits, and when to use the short forms.")
        }
    }
}

// MARK: - Study & match

struct PrepositionStudySection: View {
    let includeAdvanced: Bool
    @Binding var matchColorCoded: Bool
    /// Starts a matching round (topic, groups). Nil where the matching game isn't there: the
    /// match rows and their toggle go.
    var onMatch: ((String, Set<PrepositionCase>) -> Void)? = nil

    func poolCount(_ groups: Set<PrepositionCase>) -> Int {
        PrepositionService.prepositions(groups: groups, includeAdvanced: includeAdvanced).count
    }

    var body: some View {
        Section {
            NavigationLink {
                PrepositionCardsView()
            } label: {
                PrepositionHubRow(title: "Preposition Cards",
                                  subtitle: "Flip through meanings, cases, contractions and examples",
                                  icon: "rectangle.stack", isLauncher: false, art: .cardStack)
            }

            if let onMatch {
                Button {
                    onMatch("Prepositions", Set(PrepositionCase.allCases))
                } label: {
                    PrepositionHubRow(title: "Match the Meanings",
                                      subtitle: matchColorCoded ? "All groups mixed, colored by case" : "All groups mixed",
                                      icon: "square.grid.2x2.fill", art: .matchPairs)
                }
                .buttonStyle(.plain)

                ForEach(PrepositionCase.allCases) { group in
                    let available = poolCount([group])
                    if available >= 4 {
                        Button {
                            onMatch("\(group.germanLabel) Prepositions", [group])
                        } label: {
                            matchGroupRow(group, count: available)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Toggle("Color matching tiles by case", isOn: $matchColorCoded)
            }
        } header: {
            Text("Learn & Warm Up")
        } footer: {
            if onMatch != nil {
                Text("Start on the cards if the words themselves are new; the drills assume you know roughly what each one means. One group at a time is the gentler warm-up. Colored tiles carry the Kasus drill's colors onto the matching board; turn them off to go on meaning alone.")
            } else {
                Text("Start on the cards if the words themselves are new; the drills assume you know roughly what each one means.")
            }
        }
    }

    /// A single-group matching row, in that group's color.
    func matchGroupRow(_ group: PrepositionCase, count: Int) -> some View {
        GrammarTaskRow(icon: .art(.matchPairs),
                       title: "Match: \(group.germanLabel) only",
                       subtitle: "\(count) prepositions · \(group.englishLabel)",
                       tint: group.color)
        .contentShape(Rectangle())
    }
}

// MARK: - Verb + Präposition

extension VerbPrepositionService {
    /// The pairs have scenes to show (all of them do here; the Android app has none yet), so the
    /// rows can promise one.
    static var hasScenes: Bool { all().contains { PrepositionScene.exists(for: $0.sceneKey) } }
}

extension VerbPrepositionService.BoxCounts {
    /// The Wiederholen row's line: what's due, what's new next, how many are learned.
    var hubSubtitle: String {
        let verbCount = VerbPrepositionService.all().count
        let next = min(new, VerbPrepositionService.newPerSession)
        var parts: [String] = []
        if due > 0 { parts.append("\(due) due") }
        if next > 0 { parts.append(due > 0 ? "\(next) new" : "Start with \(next) new pairs") }
        if parts.isEmpty { parts.append("Nothing due") }
        if learned > 0 { parts.append("\(learned) of \(verbCount) learned") }
        return parts.joined(separator: " · ")
    }
}

struct VerbPrepositionLearnSection: View {
    let reviewCounts: VerbPrepositionService.BoxCounts
    let matchColorCoded: Bool
    /// Starts Paare finden. Nil where the matching game isn't there.
    var onMatch: (() -> Void)? = nil

    var body: some View {
        Section {
            NavigationLink {
                VerbPrepositionCardsView()
            } label: {
                PrepositionHubRow(title: "Verb-Karten",
                                  subtitle: VerbPrepositionService.hasScenes
                                      ? "\(VerbPrepositionService.all().count) pairs, each with its scene. Flip for the preposition and case"
                                      : "\(VerbPrepositionService.all().count) pairs. Flip for the preposition and case",
                                  icon: "rectangle.stack", isLauncher: false, art: .cardStack)
            }

            NavigationLink {
                VerbPrepositionReviewView()
            } label: {
                PrepositionHubRow(title: "Wiederholen", subtitle: reviewCounts.hubSubtitle,
                                  icon: "arrow.triangle.2.circlepath", isLauncher: false, art: .reviewQueue)
            }

            if let onMatch {
                Button {
                    onMatch()
                } label: {
                    PrepositionHubRow(title: "Paare finden",
                                      subtitle: matchColorCoded ? "Match each pair to its meaning, colored by case" : "Match each pair to its meaning",
                                      icon: "square.grid.2x2.fill", art: .matchPairs)
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("Lernen")
        } footer: {
            Text("Start with the cards. Each pair is one piece to learn: the verb, its preposition and its case. Wiederholen brings each pair back just before you'd forget it, a few new ones at a time.")
        }
    }
}

struct VerbPrepositionPracticeSection: View {
    /// The case round (Akkusativ oder Dativ?).
    let onCaseRound: () -> Void
    /// A fill-in round: the Lückentext or Die Falle.
    let onFillIn: (GrammarCategory) -> Void

    var body: some View {
        Section {
            Button {
                onCaseRound()
            } label: {
                PrepositionHubRow(title: "Akkusativ oder Dativ?",
                                  subtitle: VerbPrepositionService.hasScenes
                                      ? "The pair and its scene, one tap for the case" : "The pair, one tap for the case",
                                  icon: "arrow.left.arrow.right", art: .labelOneWord)
            }
            .buttonStyle(.plain)

            Button {
                onFillIn(VerbPrepositionService.lueckentextCategory())
            } label: {
                PrepositionHubRow(title: "Lückentext",
                                  subtitle: "Fill in the preposition and the article: „wartet ___ Bus“",
                                  icon: "text.insert", art: .wordGap)
            }
            .buttonStyle(.plain)

            Button {
                onFillIn(VerbPrepositionService.falleCategory())
            } label: {
                PrepositionHubRow(title: "Die Falle",
                                  subtitle: "Same preposition, place or verb pair? „auf dem Tisch“ vs „auf den Bus“",
                                  icon: "exclamationmark.triangle", art: .pickOfTwo, tint: CasePalette.wechsel)
            }
            .buttonStyle(.plain)
        } header: {
            Text("Üben")
        } footer: {
            Text("Die Falle mixes both tracks on purpose: a two-way preposition follows Wo/Wohin as a place, but inside a verb pair the verb decides.")
        }
    }
}
