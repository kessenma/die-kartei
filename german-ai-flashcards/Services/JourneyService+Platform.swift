//
//  JourneyService+Platform.swift
//  german-ai-flashcards
//
//  iOS's way into the shared Dein Weg rules (JourneyService.swift, DieKarteiCore): the events and
//  the probe from the SwiftData models, as JourneyView has always passed them.
//

import Foundation

extension ArchivedMemoryItem: ArchivedMemoryFacts {
    var archivedPayload: Data? { payload }
}

extension JourneyService {
    static func events(
        studyDays: [StudyDay],
        attempts: [PlacementAttempt],
        archived: [ArchivedMemoryItem],
        badges: [AchievementService.State],
        storyAttempts: [StoryQuizAttempt],
        conversations: [ChatConversation],
        recorded: [RecordedMilestone]
    ) -> [JourneyEvent] {
        events(
            studyDays: studyDays,
            attempts: attempts,
            archived: archived,
            badges: badges,
            storyAttempts: storyAttempts,
            conversations: conversations.map { (createdAt: $0.createdAt, summary: $0.summary) },
            recorded: recorded
        )
    }
}
