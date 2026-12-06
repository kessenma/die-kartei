import Foundation
import Testing
@testable import DieKarteiCore

/// XP, levels and the daily goal (`ExperienceService`, `LearnerLevel`), over Android's
/// `StudyDayRecord`. iOS reads its `StudyDay` rows through the same functions
/// (`StudyDayParityTests.bothAppsEarnTheSameXP`).
@MainActor
@Suite struct ExperienceServiceTests {
    static func day(_ key: String, _ counts: [String: Int] = [:]) -> StudyDayRecord {
        StudyDayCountsTests.day(key, counts)
    }

    static func noon(_ key: String) -> Date { StudyDayCountsTests.noon(key) }

    @Test func eachCounterEarnsItsWeight() {
        #expect(ExperienceService.xp(for: Self.day("2026-11-01")) == 0)
        #expect(ExperienceService.xp(for: Self.day("2026-11-01", ["cardsReviewed": 7])) == 7)
        #expect(ExperienceService.xp(for: Self.day("2026-11-01", ["grammarExercises": 3])) == 6)
        #expect(ExperienceService.xp(for: Self.day("2026-11-01", ["storyQuestions": 2])) == 10)
        #expect(ExperienceService.xp(for: Self.day("2026-11-01", ["conversations": 1])) == 10)
        #expect(ExperienceService.xp(for: Self.day("2026-11-01", ["gameWordsSolved": 4])) == 4)
        #expect(ExperienceService.xp(for: Self.day("2026-11-01", ["wordsDrawn": 2])) == 2)
        // Writing earns per ten words, rounded down.
        #expect(ExperienceService.xp(for: Self.day("2026-11-01", ["wordsWritten": 29])) == 2)
        #expect(ExperienceService.xp(for: Self.day("2026-11-01", ["sheetWordsWritten": 8])) == 8)
        #expect(ExperienceService.xp(for: Self.day("2026-11-01", ["hoerenItems": 6])) == 6)
        // A point per whole minute, across every time bucket.
        #expect(ExperienceService.xp(for: Self.day("2026-11-01", ["cardSeconds": 90, "hoerenSeconds": 45])) == 2)
        // The new-word counters aren't study and earn nothing.
        #expect(ExperienceService.xp(for: Self.day("2026-11-01", ["newWordsIntroduced": 10, "newWordsBonus": 10])) == 0)
    }

    @Test func totalAndTodayReadTheWholeLog() {
        let days = [
            Self.day("2026-11-01", ["cardsReviewed": 50, "cardSeconds": 600]),   // 60
            Self.day("2026-11-02", ["conversations": 2, "conversationSeconds": 300]), // 25
        ]
        #expect(ExperienceService.totalXP(days) == 85)
        #expect(ExperienceService.todayXP(days, asOf: Self.noon("2026-11-02")) == 25)
        #expect(ExperienceService.todayXP(days, asOf: Self.noon("2026-11-03")) == 0)
        #expect(ExperienceService.level(for: days).level == 1)
        #expect(ExperienceService.level(for: days).xpIntoLevel == 85)
    }

    @Test func levelCurveAndRanks() {
        #expect(LearnerLevel.threshold(forLevel: 1) == 0)
        #expect(LearnerLevel.threshold(forLevel: 2) == 100)
        #expect(LearnerLevel.threshold(forLevel: 3) == 300)
        #expect(LearnerLevel.threshold(forLevel: 5) == 1_000)
        #expect(LearnerLevel.threshold(forLevel: 10) == 4_500)
        let atStart = LearnerLevel.level(forTotalXP: 0)
        #expect(atStart.level == 1 && atStart.rank == .neuling && atStart.progress == 0)
        #expect(LearnerLevel.level(forTotalXP: 99).level == 1)
        let two = LearnerLevel.level(forTotalXP: 100)
        #expect(two.level == 2 && two.xpIntoLevel == 0 && two.xpForNextLevel == 200)
        let mid = LearnerLevel.level(forTotalXP: 400)
        #expect(mid.level == 3 && mid.rank == .anfaenger && mid.xpIntoLevel == 100 && mid.xpForNextLevel == 300)
        #expect(LearnerRank.rank(for: 13) == .sprachfreund)
        #expect(LearnerRank.rank(for: 40) == .grossmeister)
    }

    @Test func dailyGoalRing() {
        let days = [Self.day("2026-11-02", ["cardSeconds": 240, "grammarSeconds": 60])]   // 5 min
        let now = Self.noon("2026-11-02")
        #expect(ExperienceService.todaySeconds(days, asOf: now) == 300)
        #expect(ExperienceService.dailyGoalProgress(days, goalMinutes: 10, asOf: now) == 0.5)
        #expect(!ExperienceService.dailyGoalMet(days, goalMinutes: 10, asOf: now))
        // Overtime reads as a closed ring.
        #expect(ExperienceService.dailyGoalProgress(days, goalMinutes: 5, asOf: now) == 1)
        #expect(ExperienceService.dailyGoalMet(days, goalMinutes: 5, asOf: now))
        #expect(ExperienceService.dailyGoalProgress(days, goalMinutes: 0, asOf: now) == 0)
        #expect(ExperienceService.todaySeconds(days, asOf: Self.noon("2026-11-03")) == 0)
        #expect(ExperienceService.dailyGoalCaption(todaySeconds: 300, goalMinutes: 10) == "5 of 10 minutes today")
        #expect(ExperienceService.dailyGoalCaption(todaySeconds: 959, goalMinutes: 15) == "15 of 15 minutes — goal met")
    }

    @Test func goalSettingAndSummary() {
        #expect(ExperienceService.validDailyGoal(20) == 20)
        #expect(ExperienceService.validDailyGoal(0) == ExperienceService.defaultDailyGoalMinutes)
        #expect(ExperienceService.validDailyGoal(7) == 10)
        #expect(ExperienceService.settingsSummary(enabled: true, goalMinutes: 15) == "15 min/day")
        #expect(ExperienceService.settingsSummary(enabled: false, goalMinutes: 15) == "Off")
    }
}
