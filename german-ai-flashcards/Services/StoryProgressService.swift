//
//  StoryProgressService.swift
//  german-ai-flashcards
//
//  Turns story study into tracked progress, the way `MatchingStatsService` / `ArticleGameService`
//  do for the games. Three jobs:
//    1. **Write** — record reading stretches and finished quizzes (`StoryReadingSession` /
//       `StoryQuizAttempt`) and fold both into the per-day `StudyDay` log, so a story counts
//       toward the streak even when no question is ever answered.
//    2. **Hand off to the coach** — words looked up while reading and single-word fixes from
//       graded written answers flow into `LearnerProfile`, like the matching game's trouble words.
//    3. **Read** — pure aggregation over already-fetched rows, so the progress screen can compute
//       everything straight from its `@Query` and stay reactive.
//

import Foundation
import SwiftData

// The pure half (the minimum stretch, words read, the progress summary, the formats) is
// StoryProgressService+Read.swift, shared with Android.
@MainActor
enum StoryProgressService {

    // MARK: - Write

    /// Record one finished stretch of reading or listening. `countsTowardStreak` is the learner's
    /// setting — when it's off, the session is still kept for the progress screen, it just doesn't
    /// tint the calendar or keep the streak alive.
    @discardableResult
    static func recordReading(
        story: StudyStory,
        seconds: Int,
        wasListening: Bool,
        lookups: Int,
        wordsSaved: Int,
        countsTowardStreak: Bool,
        in context: ModelContext
    ) -> StoryReadingSession? {
        guard seconds >= minRecordedSeconds else { return nil }
        let session = StoryReadingSession(
            storyID: story.id,
            storyTitle: story.title,
            levelRaw: story.levelRaw,
            seconds: seconds,
            wasListening: wasListening,
            lookups: lookups,
            wordsSaved: wordsSaved
        )
        session.wordsRead = estimatedWordsRead(storyWords: story.wordCount, seconds: seconds)
        context.insert(session)
        if countsTowardStreak {
            StudyLogService.record(.storyReading(seconds), in: context)
        }
        try? context.save()
        return session
    }

    /// Record one finished comprehension quiz and count its questions toward the day.
    @discardableResult
    static func recordQuiz(
        story: StudyStory,
        questionCount: Int,
        correctCount: Int,
        durationSeconds: Int,
        wasListening: Bool,
        writtenCount: Int,
        in context: ModelContext
    ) -> StoryQuizAttempt? {
        guard questionCount > 0 else { return nil }
        let attempt = StoryQuizAttempt(
            storyID: story.id,
            storyTitle: story.title,
            levelRaw: story.levelRaw,
            questionCount: questionCount,
            correctCount: correctCount,
            durationSeconds: durationSeconds,
            wasListening: wasListening,
            writtenCount: writtenCount
        )
        context.insert(attempt)
        StudyLogService.record(
            .storyQuestions(questionCount), seconds: durationSeconds, in: context
        )
        try? context.save()
        return attempt
    }

    /// Total seconds already logged against one story — the running total its screen shows.
    static func secondsRead(storyID: UUID, in context: ModelContext) -> Int {
        let descriptor = FetchDescriptor<StoryReadingSession>(
            predicate: #Predicate { $0.storyID == storyID }
        )
        return ((try? context.fetch(descriptor)) ?? []).reduce(0) { $0 + $1.seconds }
    }

}
