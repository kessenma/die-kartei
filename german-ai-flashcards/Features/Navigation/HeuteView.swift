//
//  HeuteView.swift
//  german-ai-flashcards
//
//  Heute · Today (rooms layout, docs/NAVIGATION.md): what to do now. The week strip with the
//  streak (its one place), „Dein Plan“ (today's Up Next cut to 3–5 rows plus a rotating skill,
//  `HeutePlan`), a one-line tutor row while there is no tutor, Zuletzt (your newest things across
//  kinds), and a small Fortschritt row. This Week and the Monatsbericht live in Fortschritt now.
//

import SwiftUI
import SwiftData

struct HeuteView: View {
    @Environment(\.navServices) private var services
    @Environment(\.modelContext) private var modelContext
    @Query private var studyDays: [StudyDay]

    @State private var route: HeuteRoute?
    @State private var recent: [MeinsFeedItem] = []

    var body: some View {
        List {
            if let s = services {
                StreakCalendarSection(compact: true)

                // The plan comes straight after the week strip, so it is on screen at launch.
                TodaySection(coordinator: s.coordinator, onGenerationComplete: s.onGenerationComplete,
                             style: .heute, onOpen: { route = $0 })

                // A one-line tutor row under the plan while no tutor is on disk; nothing once one is.
                Section {
                    ModelUpgradeNudge(kind: .tutor, mlxService: s.mlxService, compact: true)
                }
                .themedListRow()

                if !recent.isEmpty {
                    Section {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(recent) { item in
                                    ZuletztCard(item: item)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                    } header: {
                        BiSectionHeader("Zuletzt", "Recent")
                    }
                }

                Section {
                    NavigationLink {
                        FortschrittView(coordinator: s.coordinator)
                    } label: {
                        FortschrittRowLabel(studyDays: studyDays, showsXP: s.modelManager.gamificationEnabled)
                    }
                    if s.modelManager.gamificationPyramidEnabled {
                        NavigationLink {
                            PyramidView(coordinator: s.coordinator)
                        } label: {
                            Label { BiText("Lernpyramide", "Learner pyramid") } icon: { Image(systemName: "triangle") }
                        }
                    }
                } header: {
                    BiSectionHeader("Fortschritt", "Progress")
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        .modifier(BiLargeTitle(de: "Heute", en: "Today"))
        .navigationDestination(item: $route) { route in
            HeuteRouteDestination(route: route)
        }
        .onAppear {
            recent = MeinsFeed.recent(MeinsStore.feed(in: modelContext, perKind: 4), limit: 8)
            if let s = services {
                CelebrationCenter.shared.evaluate(studyDays: studyDays, manager: s.modelManager)
                ProgressSnapshotService.recordIfDue(in: modelContext)
            }
        }
        .onChange(of: studyDays) {
            if let s = services { CelebrationCenter.shared.evaluate(studyDays: studyDays, manager: s.modelManager) }
        }
    }
}

/// One plan row: a check circle, the name and its line, the minutes.
struct HeutePlanRow: View {
    let item: HeutePlanItem

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(item.isDone ? AnyShapeStyle(.green) : AnyShapeStyle(.tertiary))
                .accessibilityLabel(item.isDone ? "Done" : "Not done yet")
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .strikethrough(item.isDone, color: .secondary)
                    .foregroundStyle(item.isDone ? .secondary : .primary)
                    .lineLimit(2)
                Text(item.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            Text(verbatim: "\(item.minutes) min")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }
}

/// The Fortschritt row: the level and today's XP when Gamification is on, a plain door when off
/// (the switch hides decorations, never the screen).
private struct FortschrittRowLabel: View {
    let studyDays: [StudyDay]
    let showsXP: Bool

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                BiText("Fortschritt", "Progress")
                if showsXP {
                    let level = ExperienceService.level(for: studyDays)
                    Text(verbatim: "Level \(level.level) · \(level.rank.germanName) · +\(ExperienceService.todayXP(studyDays)) XP heute")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Your week, your month, your path")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } icon: {
            Image(systemName: "chart.line.uptrend.xyaxis")
        }
    }
}

/// A Zuletzt card: one of your newest things, any kind.
private struct ZuletztCard: View {
    let item: MeinsFeedItem
    @Environment(\.appTheme) private var theme

    var body: some View {
        MeinsItemRow(item: item, isPinned: false, onTogglePin: nil)
            .buttonStyle(.plain)
            .foregroundStyle(.primary)
            .frame(width: 200, alignment: .leading)
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: theme.innerRadius(14), style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
    }
}

/// The screen a plan row opens.
struct HeuteRouteDestination: View {
    let route: HeuteRoute
    @Environment(\.navServices) private var services
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        if let s = services {
            switch route.target {
            case .skill(let skill):
                if let id = skill.featureID {
                    FeatureDestination(featureID: id)
                } else {
                    RoomDestination(room: skill.room)
                }
            case .intent(let intent):
                intentDestination(intent, s)
            }
        }
    }

    @ViewBuilder
    private func intentDestination(_ intent: TodayIntent, _ s: NavServices) -> some View {
        let mm = s.modelManager
        let mlx = s.mlxService
        switch intent {
        case .grammar(let focus):
            if case .prepositionHub(let verbTrack) = GrammarRoute(focus) {
                PrepositionHubView(modelManager: mm, mlxService: mlx, initialTrack: verbTrack ? .verb : nil)
            }
        case .chat: ConversationListView(modelManager: mm, mlxService: mlx)
        case .buildDrillDeck: DrillDeckView()
        case .generateDeck: HomeView(service: s.coordinator, onGenerationComplete: s.onGenerationComplete)
        case .verbReview: VerbPrepositionReviewView()
        case .hoerCheck: HoerenCheckView(modelManager: mm)
        case .foerderplan: FoerderplanView(modelManager: mm)
        case .beforeClass(let id):
            if let course = course(id) { BeforeClassView(course: course, modelManager: mm, mlxService: mlx) }
        case .afterClass(let id):
            if let course = course(id) { AfterClassView(course: course, modelManager: mm, mlxService: mlx) }
        case .worksheetRedo(let id):
            if let material = material(id) { WorksheetRedoView(material: material, modelManager: mm, mlxService: mlx) }
        case .write(let prompt):
            JournalTodayWriteView(prompt: prompt, modelManager: mm, mlxService: mlx)
        case .reviewDueCards, .resumePausedDeck, .wortschatz, .easyRound, .classWords:
            EmptyView()
        }
    }

    private func course(_ id: UUID) -> ClassCourse? {
        var d = FetchDescriptor<ClassCourse>(predicate: #Predicate { $0.id == id })
        d.fetchLimit = 1
        return (try? modelContext.fetch(d))?.first
    }

    private func material(_ id: UUID) -> ClassMaterial? {
        var d = FetchDescriptor<ClassMaterial>(predicate: #Predicate { $0.id == id })
        d.fetchLimit = 1
        return (try? modelContext.fetch(d))?.first
    }
}
