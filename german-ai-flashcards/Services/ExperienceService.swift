//
//  ExperienceService.swift
//  german-ai-flashcards
//
//  Turns the existing `StudyDay` log into XP. Every activity already writes its counts and its
//  seconds into the per-day row (flashcards via `DeckStore.saveQuizResult`, drills via
//  `saveGrammarQuizResult`, chats via `LearnerMemoryService.applySession`, stories via the
//  reading timer and quiz) — so XP is a pure read over data that already exists, and leveling
//  up needs no storage of its own.
//
//  The weights lean on *finishing things* (a review, a quiz, a chat) with a small drip for
//  time-on-task, so points track learning behavior rather than app-opens.
//
//  Shared with Android (DieKarteiCore): it reads any `StudyDayCounts` row — iOS's `StudyDay`,
//  Android's `StudyDayRecord` — by the counters' sync payload names.
//

import Foundation

nonisolated enum ExperienceService {

    // MARK: Weights (tuning lives here and nowhere else)

    static let xpPerCard = 1            // flashcard reviewed (any style, matching, cloze)
    static let xpPerGrammar = 2         // grammar exercise / der-die-das / Kasus item
    static let xpPerStoryQuestion = 5   // comprehension question answered
    static let xpPerConversation = 10   // chat finished
    static let xpPerGameWord = 1        // a word solved in a Spiele round
    static let xpPerDrawnWord = 1       // a word drawn in the Zeichnen room
    static let xpPerTenWrittenWords = 1 // ten words written in the Schreiben room
    static let xpPerSheetWord = 1       // a word on a Schreibblatt sheet marked Fertig
    static let xpPerHoerenItem = 1      // a number, sentence or summary in the Hören room
    static let xpPerMinute = 1          // any study minute (reading, listening, reviewing…)

    // MARK: Read

    /// XP one day earned.
    static func xp<D: StudyDayCounts>(for day: D) -> Int {
        day.count("cardsReviewed") * xpPerCard
            + day.count("grammarExercises") * xpPerGrammar
            + day.count("storyQuestions") * xpPerStoryQuestion
            + day.count("conversations") * xpPerConversation
            + day.count("gameWordsSolved") * xpPerGameWord
            + day.count("wordsDrawn") * xpPerDrawnWord
            + (day.count("wordsWritten") / 10) * xpPerTenWrittenWords
            + day.count("sheetWordsWritten") * xpPerSheetWord
            + day.count("hoerenItems") * xpPerHoerenItem
            + (day.totalSeconds / 60) * xpPerMinute
    }

    /// Lifetime XP across the whole log.
    static func totalXP<D: StudyDayCounts>(_ days: [D]) -> Int {
        days.reduce(0) { $0 + xp(for: $1) }
    }

    /// XP earned today — the "+N heute" line on the level card.
    static func todayXP<D: StudyDayCounts>(_ days: [D], asOf now: Date = Date(),
                                           calendar: Calendar = .current) -> Int {
        let today = calendar.startOfDay(for: now)
        guard let day = days.first(where: { calendar.startOfDay(for: $0.dayStart) == today }) else { return 0 }
        return xp(for: day)
    }

    /// The level a lifetime XP figure lands on.
    static func level<D: StudyDayCounts>(for days: [D]) -> LearnerLevel {
        LearnerLevel.level(forTotalXP: totalXP(days))
    }

    // MARK: - Daily goal

    /// The goal choices offered in Settings, in minutes.
    static let dailyGoalOptions = [5, 10, 15, 20, 30]
    static let defaultDailyGoalMinutes = 10

    /// Seconds studied today toward the ring.
    static func todaySeconds<D: StudyDayCounts>(_ days: [D], asOf now: Date = Date(),
                                                calendar: Calendar = .current) -> Int {
        let today = calendar.startOfDay(for: now)
        return days.first(where: { calendar.startOfDay(for: $0.dayStart) == today })?.totalSeconds ?? 0
    }

    /// Ring fill, 0…1 (capped — overtime reads as a closed ring, not an overflowing one).
    static func dailyGoalProgress<D: StudyDayCounts>(_ days: [D], goalMinutes: Int, asOf now: Date = Date(),
                                                     calendar: Calendar = .current) -> Double {
        dailyGoalProgress(todaySeconds: todaySeconds(days, asOf: now, calendar: calendar), goalMinutes: goalMinutes)
    }

    /// Ring fill for a number of seconds already read off the log.
    static func dailyGoalProgress(todaySeconds: Int, goalMinutes: Int) -> Double {
        guard goalMinutes > 0 else { return 0 }
        return min(1, Double(todaySeconds) / Double(goalMinutes * 60))
    }

    static func dailyGoalMet<D: StudyDayCounts>(_ days: [D], goalMinutes: Int, asOf now: Date = Date(),
                                                calendar: Calendar = .current) -> Bool {
        dailyGoalProgress(days, goalMinutes: goalMinutes, asOf: now, calendar: calendar) >= 1
    }

    /// The line under „Tagesziel · Daily Goal“ on Home.
    static func dailyGoalCaption(todaySeconds: Int, goalMinutes: Int) -> String {
        let minutes = todaySeconds / 60
        if dailyGoalProgress(todaySeconds: todaySeconds, goalMinutes: goalMinutes) >= 1 {
            return "\(minutes) of \(goalMinutes) minutes — goal met"
        }
        return "\(minutes) of \(goalMinutes) minutes today"
    }

    /// A stored goal, or the default when it isn't one of the choices (never set, or an old value).
    static func validDailyGoal(_ stored: Int) -> Int {
        dailyGoalOptions.contains(stored) ? stored : defaultDailyGoalMinutes
    }

    /// Settings ▸ Gamification's row summary.
    static func settingsSummary(enabled: Bool, goalMinutes: Int) -> String {
        enabled ? "\(goalMinutes) min/day" : "Off"
    }
}
