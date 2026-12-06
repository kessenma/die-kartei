//
//  PyramidCoachSection.swift
//  german-ai-flashcards
//
//  "Wo du stehst · Where You Stand" — the pyramid screen's holistic read of the learner: one row
//  per skill area, each pairing the app's two evidence sources. The *check* chip is the placement
//  snapshot (what you brought with you); the verdict line is what the coach keeps measuring as you
//  practice. Where the two disagree, measured wins — the same rule the pyramid's credit math
//  follows, surfaced in words.
//
//  Deliberately a pure read: this section writes nothing, and owns its own queries the way
//  StreakCalendarSection does, so it drops into the pyramid's List as one self-contained piece.
//  The rows' rules are the core's `PyramidCoachAreas` and a row is drawn by the shared
//  `PyramidCoachAreaLabel` (PyramidRows.swift), so Android reads the same verdicts.
//

import SwiftUI
import SwiftData

struct PyramidCoachSection: View {
    var modelManager: MLXModelManager
    var mlxService: MLXGenerationService
    /// The applied check, passed in rather than read here: it lives in UserDefaults, which SwiftUI
    /// can't observe, so the parent re-passes it when its `placementRevision` bumps.
    var placement: PlacementResult?

    @Environment(ActivityRouter.self) private var router
    @Environment(\.modelContext) private var modelContext
    @Environment(\.appTheme) private var theme

    @Query private var profiles: [LearnerProfile]
    @Query private var cards: [SavedCard]
    @Query private var prepositionStats: [PrepositionStat]
    @Query private var articleStats: [ArticleWordStat]
    @Query private var matchingStats: [MatchingPairStat]

    var body: some View {
        let rows = self.rows
        if !rows.isEmpty {
            Section {
                ForEach(rows) { row in
                    areaRow(row)
                }
                NavigationLink {
                    CoachNotesView(modelManager: modelManager)
                } label: {
                    Label("The coach's full notes", systemImage: "brain.head.profile")
                        .font(.subheadline)
                }
                if hasCheck {
                    NavigationLink {
                        PlacementReviewView(modelManager: modelManager)
                    } label: {
                        Label("What the check saw", systemImage: "list.bullet.rectangle")
                            .font(.subheadline)
                    }
                }
            } header: {
                Text(PyramidCoachAreaLabel.header).themedSectionHeader()
            } footer: {
                Text(PyramidCoachAreas.footer(hasCheck: hasCheck))
                    .font(.caption2)
            }
            .themedListRow()
        }
    }

    // MARK: - Rendering

    @ViewBuilder
    private func areaRow(_ row: PyramidCoachArea) -> some View {
        switch row.route {
        case .articleGame:
            NavigationLink { ArticleGameSetupView(modelManager: modelManager, mlxService: mlxService) } label: {
                PyramidCoachAreaLabel(area: row)
            }
        case .prepositionHub(let verbTrack):
            prepositionHubLink(row, verbTrack: verbTrack)
        case .grammarHub:
            NavigationLink { GrammarHubView(modelManager: modelManager, mlxService: mlxService) } label: {
                PyramidCoachAreaLabel(area: row)
            }
        case .focus(let focus):
            // A focus's practice: the preposition hub is a push, the rest a tap (`GrammarRoute`).
            let route = GrammarRoute(focus)
            if case .prepositionHub(let verbTrack) = route {
                prepositionHubLink(row, verbTrack: verbTrack)
            } else if case .lesson(let focus) = route {
                LessonRowButton(focus: focus) { PyramidCoachAreaLabel(area: row, chevron: true) }
            } else {
                Button { open(route) } label: {
                    PyramidCoachAreaLabel(area: row, chevron: true)
                }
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

    private func prepositionHubLink(_ row: PyramidCoachArea, verbTrack: Bool) -> some View {
        NavigationLink { PrepositionHubView(modelManager: modelManager, initialTrack: verbTrack ? .verb : nil) } label: {
            PyramidCoachAreaLabel(area: row)
        }
    }

    // MARK: - Inputs

    private var profile: LearnerProfile? { profiles.first }

    private var hasCheck: Bool { PyramidCoachAreas.hasCheck(placement) }

    /// Which row reads a grammar focus (the rule is the core's `PyramidCoachAreas.area(for:)`).
    typealias Area = PyramidCoachAreas.Area

    static func area(for focus: GrammarFocus) -> Area {
        PyramidCoachAreas.area(for: focus)
    }

    /// A launch route's tap. The hub and the lesson have their own row views (`areaRow`).
    private func open(_ route: GrammarRoute) {
        if case .launch(let activity) = route.resolve(in: modelContext, level: modelManager.germanLevel) {
            router.launch(activity)
        }
    }

    // MARK: - The areas

    /// The rows, by the shared rules (PyramidCoachAreas.swift), growth areas first.
    private var rows: [PyramidCoachArea] {
        PyramidCoachAreas.rows(PyramidCoachAreas.Inputs(
            grammar: profile?.grammar ?? [:],
            placement: placement,
            learnedWords: PyramidService.learnedWords(
                cards: cards, articleStats: articleStats, matchingStats: matchingStats
            ).count,
            trickyWords: matchingStats.filter(\.isTricky).count + articleStats.filter(\.isTricky).count,
            trickyNouns: articleStats.filter(\.isTricky).count,
            trickyPrepositions: prepositionStats.filter(\.isTricky).count,
            slips: profile?.slips.count ?? 0
        ))
    }
}

// MARK: - Lesson row

/// A row that opens a structure's quick lesson. The sheet hangs on the row itself, which is on
/// screen when it's tapped; the Section's header may already have scrolled away.
private struct LessonRowButton<RowLabel: View>: View {
    let focus: GrammarFocus
    @ViewBuilder var label: RowLabel

    @State private var isPresented = false

    var body: some View {
        Button { isPresented = true } label: { label }
            .buttonStyle(.plain)
            .sheet(isPresented: $isPresented) {
                GrammarLessonSheet(focus: focus)
            }
    }
}
