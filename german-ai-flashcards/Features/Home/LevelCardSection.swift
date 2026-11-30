//
//  LevelCardSection.swift
//  german-ai-flashcards
//
//  The gamification strip at the top of the Home hub's For You mode: the level card (rank,
//  progress to next, "+N heute"), the Tagesziel ring (today's minutes against the goal), and
//  the pyramid teaser (the first two rows are LevelCardRows.swift, shared with Android).
//  Everything derives from the `StudyDay` log via `ExperienceService` /
//  `PyramidService` — this section stores nothing. Hidden entirely when Settings ▸ Gamification
//  is off; the ring and pyramid rows also follow their own per-feature switches.
//

import SwiftUI
import SwiftData

struct LevelCardSection: View {
    @Bindable var coordinator: GenerationCoordinator


    @Query private var studyDays: [StudyDay]
    @Query private var profiles: [LearnerProfile]
    @Query private var cards: [SavedCard]
    @Query private var prepositionStats: [PrepositionStat]
    @Query private var storyAttempts: [StoryQuizAttempt]
    @Query private var articleStats: [ArticleWordStat]
    @Query private var matchingStats: [MatchingPairStat]
    @Query private var conversations: [ChatConversation]

    private var level: LearnerLevel { ExperienceService.level(for: studyDays) }

    private var goalMinutes: Int { coordinator.modelManager.dailyGoalMinutes }

    private var pyramidLayers: [PyramidLayerState] {
        PyramidService.layers(from: PyramidService.snapshot(
            prepositionStats: prepositionStats,
            cards: cards,
            storyAttempts: storyAttempts,
            profile: profiles.first,
            studyDays: studyDays,
            articleStats: articleStats,
            matchingStats: matchingStats,
            placement: PlacementService.current,
            conversations: conversations
        ))
    }

    private func pyramidCaption(_ layers: [PyramidLayerState]) -> String {
        let earned = PyramidService.overallEarnedFill(layers)
        let total = PyramidService.overallFill(layers)
        let built = "\(Int((earned * 100).rounded()))% built"
        guard total > earned + 0.005 else { return built }
        return "\(built) · blueprint from your check"
    }

    var body: some View {
        Section {
            // Level card → Fortschritt.
            NavigationLink {
                FortschrittView(coordinator: coordinator)
            } label: {
                LevelCardLabel(level: level, todayXP: ExperienceService.todayXP(studyDays))
            }

            // Tagesziel ring.
            DailyGoalRow(todaySeconds: ExperienceService.todaySeconds(studyDays), goalMinutes: goalMinutes)

            // Pyramid teaser → Lernpyramide.
            if coordinator.modelManager.gamificationPyramidEnabled {
                let layers = pyramidLayers
                NavigationLink {
                    PyramidView(coordinator: coordinator)
                } label: {
                    HStack(spacing: 12) {
                        PyramidGlyph(layers: layers)
                            .frame(width: 38, height: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Deine Pyramide · Your Pyramid")
                                .themedLabel(.subheadline, size: 15)
                                .fontWeight(.semibold)
                                .foregroundStyle(.primary)
                            // "Built" always means proven. An estimate is reported beside it, never
                            // folded into it — the teaser must not quietly inflate the headline.
                            Text(pyramidCaption(layers))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        } header: {
            Text("Fortschritt · Progress").themedSectionHeader()
        }
        .themedListRow()
    }
}
