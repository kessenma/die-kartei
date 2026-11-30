@testable import DieKarteiCore
@testable import KarteiStore
import SwiftUI

/// iOS's Fortschritt screen (pushed from the level card on Home): the level and the Abzeichen
/// grid, iOS's sections (FortschrittSections.swift). Badges are evaluated here on appear, as on
/// iOS, by the shared rules (`AchievementService`); new ones throw a celebration. iOS's pyramid
/// teaser, Gespräche and Dein Weg aren't on Android yet.
struct FortschrittView: View {
    @State var log = StudyLog.shared
    @State var settings = LearnerSettings.shared
    @State var badgeStates: [AchievementService.State] = []

    var body: some View {
        let days = log.days
        List {
            FortschrittLevelSection(level: ExperienceService.level(for: days),
                                    todayXP: ExperienceService.todayXP(days))
            if settings.gamificationBadgesEnabled {
                BadgeGridSection(states: badgeStates)
            }
        }
        .navigationTitle("Fortschritt")
        .navigationBarTitleDisplayMode(.inline)
        .themedListScreen()
        .onAppear { evaluateAchievements() }
    }

    /// iOS's `evaluateAchievements`, from Android's stores. Stories and the pyramid aren't here, so
    /// their badges wait.
    func evaluateAchievements() {
        let days = log.days
        let snapshot = AchievementSnapshot(
            streak: log.streak,
            savedCards: Self.savedCards,
            cardsReviewed: days.reduce(0) { $0 + $1.count("cardsReviewed") },
            conversations: days.reduce(0) { $0 + $1.count("conversations") },
            perfectMatchingRound: MatchingHistory.shared.rounds.contains(where: \.isPerfect),
            perfectArticleRound: ArticleHistory.shared.rounds.contains(where: \.isPerfect),
            perfectPrepositionRound: PrepositionHistory.shared.rounds.contains(where: \.isPerfect),
            storyQuizzes: StoryLibrary.shared.attempts.count,
            perfectStoryQuiz: StoryLibrary.shared.attempts.contains(where: \.isPerfect),
            solidGrammarSkills: AchievementSnapshot.solidGrammarSkills(CoachMemory.shared.memory.grammar),
            completedPyramidLayers: 0
        )
        badgeStates = AchievementService.evaluate(snapshot: snapshot, manager: settings, celebrate: true) { _ in }
    }

    /// Cards across all decks, as iOS counts its `SavedCard`s: iOS's Goethe box holds a card for
    /// every word once it exists, so the box counts whole once a word has been rated here.
    static var savedCards: Int {
        let all = AppDatabase.records?.records(CardRecord.self) ?? []
        let box = StudyStore.shared
        guard !box.cards.isEmpty else { return all.count }
        let boxDeck = SyncSingletonDecks.wortschatzDeckID
        return all.filter { $0.deck != boxDeck }.count + box.box.count
    }
}
