//
//  FortschrittView.swift
//  german-ai-flashcards
//
//  Fortschritt — the gamification home, pushed from the level card on Home. Three parts:
//  the level (rank, progress to the next), the Abzeichen grid (badges earned from real
//  milestones — evaluated here on appear, where new ones celebrate), and the pyramid teaser
//  into the Lernpyramide. Everything is derived from the study log + stats; this screen stores
//  nothing of its own. The level and badge sections are FortschrittSections.swift (shared with
//  Android).
//

import SwiftUI
import SwiftData

struct FortschrittView: View {
    @Bindable var coordinator: GenerationCoordinator

    @Environment(\.appTheme) private var theme

    @Query private var studyDays: [StudyDay]
    @Query private var profiles: [LearnerProfile]
    @Query private var cards: [SavedCard]
    @Query private var matchingRounds: [MatchingRound]
    @Query private var articleRounds: [ArticleRound]
    @Query private var prepositionRounds: [PrepositionRound]
    @Query private var storyAttempts: [StoryQuizAttempt]
    @Query private var prepositionStats: [PrepositionStat]
    @Query private var articleStats: [ArticleWordStat]
    @Query private var matchingStats: [MatchingPairStat]
    @Query private var conversations: [ChatConversation]

    @State private var badgeStates: [AchievementService.State] = []

    private var level: LearnerLevel { ExperienceService.level(for: studyDays) }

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

    var body: some View {
        List {
            levelSection

            if coordinator.modelManager.gamificationBadgesEnabled {
                badgeSection
            }

            if coordinator.modelManager.gamificationPyramidEnabled {
                pyramidSection
            }

            journeySection
        }
        .navigationTitle("Fortschritt")
        .navigationBarTitleDisplayMode(.inline)
        .themedListScreen()
        .onAppear { evaluateAchievements() }
    }

    // MARK: - Level

    private var levelSection: some View {
        FortschrittLevelSection(level: level, todayXP: ExperienceService.todayXP(studyDays))
    }

    // MARK: - Badges

    private var badgeSection: some View {
        BadgeGridSection(states: badgeStates)
    }

    // MARK: - Pyramid teaser

    private var pyramidSection: some View {
        let layers = pyramidLayers
        let fill = PyramidService.overallEarnedFill(layers)
        let estimated = PyramidService.overallFill(layers) - fill
        return Section {
            NavigationLink {
                PyramidView(coordinator: coordinator)
            } label: {
                HStack(spacing: 12) {
                    PyramidGlyph(layers: layers)
                        .frame(width: 44, height: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Lernpyramide · Learning Pyramid")
                            .themedLabel(.subheadline, size: 15)
                            .fontWeight(.semibold)
                            .foregroundStyle(.primary)
                        Text("\(Int((fill * 100).rounded()))% built — \(layers.filter(\.isComplete).count) of \(layers.count) layers"
                             + (estimated > 0.005 ? " · blueprint applied" : ""))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }
            if !conversations.isEmpty {
                NavigationLink {
                    ConversationQualityView()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "bubble.left.and.bubble.right")
                            .font(.title3)
                            .foregroundStyle(PyramidLayerID.spitze.tint)
                            .frame(width: 44, height: 38)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Gespräche · Conversations")
                                .themedLabel(.subheadline, size: 15)
                                .fontWeight(.semibold)
                                .foregroundStyle(.primary)
                            Text("How well you're holding them, and what the Spitze asks for")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        } header: {
            Text("Der Weg · The Path").themedSectionHeader()
        }
        .themedListRow()
    }

    // MARK: - Journey

    /// „Dein Weg" — the timeline of where the learner started and everything conquered since.
    /// Not gated on the pyramid switch: the journey is broader than one visualization.
    private var journeySection: some View {
        Section {
            NavigationLink {
                JourneyView(modelManager: coordinator.modelManager)
            } label: {
                HStack(spacing: 12) {
                    BauhausIcon(assetName: "pyramid-icon-weiterbauen",
                                fallbackSystemImage: "point.topleft.down.to.point.bottomright.curvepath",
                                fallbackTint: .orange,
                                fallbackBackground: Color.orange.opacity(0.14),
                                size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Dein Weg · Your Journey")
                            .themedLabel(.subheadline, size: 15)
                            .fontWeight(.semibold)
                            .foregroundStyle(.primary)
                        Text("Where you started, what you've conquered, how far you've come")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .themedListRow()
    }

    // MARK: - Evaluation

    /// Builds the snapshot from live data and runs the badge rules. Newly earned badges fire
    /// their celebration through the shared center (shown by the overlay at the app root).
    @MainActor
    private func evaluateAchievements() {
        let snapshot = AchievementSnapshot(
            streak: StudyLogService.currentStreak(studyDays),
            savedCards: cards.count,
            cardsReviewed: studyDays.reduce(0) { $0 + $1.cardsReviewed },
            conversations: studyDays.reduce(0) { $0 + $1.conversations },
            perfectMatchingRound: matchingRounds.contains(where: \.isPerfect),
            perfectArticleRound: articleRounds.contains(where: \.isPerfect),
            perfectPrepositionRound: prepositionRounds.contains(where: \.isPerfect),
            storyQuizzes: storyAttempts.count,
            perfectStoryQuiz: storyAttempts.contains(where: \.isPerfect),
            solidGrammarSkills: solidGrammarCount,
            completedPyramidLayers: pyramidLayers.filter(\.isComplete).count
        )
        badgeStates = AchievementService.evaluate(
            snapshot: snapshot,
            manager: coordinator.modelManager,
            celebrate: true
        ) { _ in /* the center presents; nothing extra to do here */ }
    }

    /// Skills the coach has seen and currently rates below the shaky threshold.
    private var solidGrammarCount: Int {
        AchievementSnapshot.solidGrammarSkills(profiles.first?.grammar ?? [:])
    }
}
