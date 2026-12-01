//
//  PyramidService+Platform.swift
//  german-ai-flashcards
//
//  iOS's way into the shared pyramid rules (PyramidService.swift, DieKarteiCore): the snapshot
//  from the SwiftData models, as every iOS caller has always passed them.
//

import Foundation

extension PyramidService {
    static func snapshot(
        prepositionStats: [PrepositionStat],
        cards: [SavedCard],
        storyAttempts: [StoryQuizAttempt],
        profile: LearnerProfile?,
        studyDays: [StudyDay],
        articleStats: [ArticleWordStat] = [],
        matchingStats: [MatchingPairStat] = [],
        placement: PlacementResult? = nil,
        conversations: [ChatConversation] = []
    ) -> PyramidSnapshot {
        snapshot(
            prepositionStats: prepositionStats,
            cards: cards,
            storyAttempts: storyAttempts,
            grammar: profile?.grammar ?? [:],
            conversationsLogged: studyDays.reduce(0) { $0 + $1.conversations },
            articleStats: articleStats,
            matchingStats: matchingStats,
            placement: placement,
            conversationSummaries: conversations.map { $0.summary }
        )
    }
}
