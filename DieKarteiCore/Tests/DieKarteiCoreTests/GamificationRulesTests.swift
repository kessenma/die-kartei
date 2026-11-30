import Foundation
import Testing
@testable import DieKarteiCore

/// Badges, celebrations and the streak calendar's rules (`AchievementService`,
/// `CelebrationCenter`, StreakCalendar.swift), over Android's `StudyDayRecord`. iOS runs the same
/// code over its `StudyDay` rows.
@MainActor
@Suite(.serialized) struct GamificationRulesTests {
    static func day(_ key: String, _ counts: [String: Int] = [:]) -> StudyDayRecord {
        StudyDayCountsTests.day(key, counts)
    }

    static func noon(_ key: String) -> Date { StudyDayCountsTests.noon(key) }

    /// A day `back` days before today.
    static func daysAgo(_ back: Int, _ counts: [String: Int]) -> StudyDayRecord {
        let date = Calendar.current.date(byAdding: .day, value: -back, to: Calendar.current.startOfDay(for: Date()))!
        return day(SyncDayKey.key(for: date), counts)
    }

    /// Fresh defaults for one test; the old store comes back afterwards.
    static func withFreshDefaults(_ body: () throws -> Void) rethrows {
        let saved = SharedDefaults.store
        let name = "gamification-tests-\(UUID().uuidString)"
        SharedDefaults.store = UserDefaults(suiteName: name)!
        defer {
            SharedDefaults.store.removePersistentDomain(forName: name)
            SharedDefaults.store = saved
            CelebrationCenter.shared.dismiss()
        }
        CelebrationCenter.shared.dismiss()
        try body()
    }

    final class Host: GamificationHost {
        var gamificationEnabled = true
        var dailyGoalMinutes = 10
        var gamificationCelebrationsEnabled = true
        var gamificationBadgesEnabled = true
        var gamificationPyramidEnabled = true
        var gamificationRememberProbeEnabled = true
        var germanLevel: CEFRLevel = .a1
        var germanLevelIsDeclared = true
        var hapticFeedbackMode: HapticFeedbackMode = .off
    }

    static func snapshot(streak: Int = 0, savedCards: Int = 0, cardsReviewed: Int = 0, conversations: Int = 0,
                         solidGrammarSkills: Int = 0) -> AchievementSnapshot {
        AchievementSnapshot(streak: streak, savedCards: savedCards, cardsReviewed: cardsReviewed,
                            conversations: conversations, perfectMatchingRound: false,
                            perfectArticleRound: false, perfectPrepositionRound: false,
                            storyQuizzes: 0, perfectStoryQuiz: false,
                            solidGrammarSkills: solidGrammarSkills, completedPyramidLayers: 0)
    }

    static func earned(_ snapshot: AchievementSnapshot) -> Set<String> {
        Set(AchievementService.catalog.filter { $0.rule(snapshot) }.map(\.achievement.id))
    }

    // MARK: Badges

    @Test func catalogHasSixteenBadgesWithUniqueIDs() {
        let ids = AchievementService.catalog.map(\.achievement.id)
        #expect(ids.count == 16)
        #expect(Set(ids).count == 16)
        #expect(ids.first == "first-steps")
    }

    @Test func badgeRulesReadTheSnapshot() {
        #expect(Self.earned(Self.snapshot()).isEmpty)
        #expect(Self.earned(Self.snapshot(cardsReviewed: 1)) == ["first-steps"])
        #expect(Self.earned(Self.snapshot(streak: 6)).isEmpty)
        #expect(Self.earned(Self.snapshot(streak: 7)) == ["streak-7"])
        #expect(Self.earned(Self.snapshot(streak: 30)) == ["streak-7", "streak-30"])
        #expect(Self.earned(Self.snapshot(savedCards: 500)) == ["words-100", "words-500"])
        #expect(Self.earned(Self.snapshot(cardsReviewed: 500)).contains("reviews-500"))
        #expect(Self.earned(Self.snapshot(conversations: 10)) == ["first-steps", "chat-10"])
        let half = GrammarFocus.allCases.count / 2
        #expect(!Self.earned(Self.snapshot(solidGrammarSkills: half - 1)).contains("grammar-solid"))
        #expect(Self.earned(Self.snapshot(solidGrammarSkills: half)).contains("grammar-solid"))
    }

    @Test func firstEvaluationSeedsQuietlyThenNewBadgesCelebrate() {
        Self.withFreshDefaults {
            let host = Host()
            var newly: [String] = []
            // A learner with history: the first look records the dates and throws nothing.
            let first = AchievementService.evaluate(snapshot: Self.snapshot(streak: 7, cardsReviewed: 3),
                                                    manager: host, celebrate: true) { newly.append($0.id) }
            #expect(newly.isEmpty)
            #expect(CelebrationCenter.shared.current == nil)
            #expect(first.filter(\.isEarned).map(\.id) == ["first-steps", "streak-7"])
            #expect(AchievementService.hasSeededBadges)

            // The next badge earned afterwards celebrates, once.
            _ = AchievementService.evaluate(snapshot: Self.snapshot(streak: 7, cardsReviewed: 3, conversations: 10),
                                            manager: host, celebrate: true) { newly.append($0.id) }
            #expect(newly == ["chat-10"])
            #expect(CelebrationCenter.shared.current?.id == "achievement.chat-10")
            CelebrationCenter.shared.dismiss()
            _ = AchievementService.evaluate(snapshot: Self.snapshot(streak: 7, cardsReviewed: 3, conversations: 10),
                                            manager: host, celebrate: true) { newly.append($0.id) }
            #expect(newly == ["chat-10"])
            #expect(AchievementService.states().filter(\.isEarned).count == 3)
        }
    }

    /// Earned dates are kept as Data (as on iOS); the string Android's first badge builds wrote
    /// still reads, and the next save turns it back into Data.
    @Test func earnedDatesAreDataAndTheOldStringStillReads() throws {
        try Self.withFreshDefaults {
            let earned = Date(timeIntervalSinceReferenceDate: 817_751_261)
            let json = try JSONEncoder().encode(["first-steps": earned])
            SharedDefaults.store.set(String(decoding: json, as: UTF8.self), forKey: "achievements.earnedAt")
            SharedDefaults.store.set(true, forKey: "achievements.seeded")
            #expect(AchievementService.states().first { $0.id == "first-steps" }?.earnedAt == earned)

            _ = AchievementService.evaluate(snapshot: Self.snapshot(streak: 7, cardsReviewed: 3),
                                            manager: Host(), celebrate: false) { _ in }
            CelebrationCenter.shared.dismiss()
            #expect(SharedDefaults.store.data(forKey: "achievements.earnedAt") != nil)
            let states = AchievementService.states()
            #expect(states.first { $0.id == "first-steps" }?.earnedAt == earned)
            #expect(states.first { $0.id == "streak-7" }?.isEarned == true)
        }
    }

    @Test func badgesSwitchedOffRecordWithoutCelebrating() {
        Self.withFreshDefaults {
            let host = Host()
            host.gamificationBadgesEnabled = false
            _ = AchievementService.evaluate(snapshot: Self.snapshot(), manager: host, celebrate: true) { _ in }
            _ = AchievementService.evaluate(snapshot: Self.snapshot(cardsReviewed: 1), manager: host, celebrate: true) { _ in }
            #expect(CelebrationCenter.shared.current == nil)
            #expect(AchievementService.states().first?.isEarned == true)
        }
    }

    // MARK: Celebrations

    @Test func levelUpIsSeededThenCelebrated() {
        Self.withFreshDefaults {
            let host = Host()
            host.dailyGoalMinutes = 30
            // 150 XP: level 2, seeded silently on the first look.
            let start = [Self.daysAgo(3, ["cardsReviewed": 150])]
            CelebrationCenter.shared.evaluate(studyDays: start, manager: host)
            #expect(CelebrationCenter.shared.current == nil)
            // 300 XP: level 3.
            let more = start + [Self.daysAgo(2, ["cardsReviewed": 150])]
            CelebrationCenter.shared.evaluate(studyDays: more, manager: host)
            #expect(CelebrationCenter.shared.current?.id == "levelUp.3")
            CelebrationCenter.shared.dismiss()
            CelebrationCenter.shared.evaluate(studyDays: more, manager: host)
            #expect(CelebrationCenter.shared.current == nil)
        }
    }

    @Test func dailyGoalCelebratesOnceADay() {
        Self.withFreshDefaults {
            let host = Host()
            let today = [Self.daysAgo(0, ["cardSeconds": 600])]
            CelebrationCenter.shared.evaluate(studyDays: today, manager: host)
            #expect(CelebrationCenter.shared.current?.id == "dailyGoal")
            #expect(CelebrationCenter.shared.current?.title == "Tagesziel erreicht!")
            CelebrationCenter.shared.dismiss()
            CelebrationCenter.shared.evaluate(studyDays: today, manager: host)
            #expect(CelebrationCenter.shared.current == nil)
        }
    }

    @Test func streakMilestonesFireOnceEachAndOneAtATime() {
        Self.withFreshDefaults {
            let host = Host()
            host.dailyGoalMinutes = 30
            let week = (0..<15).map { Self.daysAgo($0, ["cardsReviewed": 1]) }
            CelebrationCenter.shared.evaluate(studyDays: week, manager: host)
            #expect(CelebrationCenter.shared.current?.id == "streak.7")
            CelebrationCenter.shared.dismiss()
            CelebrationCenter.shared.evaluate(studyDays: week, manager: host)
            #expect(CelebrationCenter.shared.current?.id == "streak.14")
            CelebrationCenter.shared.dismiss()
            CelebrationCenter.shared.evaluate(studyDays: week, manager: host)
            #expect(CelebrationCenter.shared.current == nil)
        }
    }

    @Test func switchesOffMeanNoCelebrations() {
        Self.withFreshDefaults {
            let host = Host()
            host.gamificationCelebrationsEnabled = false
            CelebrationCenter.shared.evaluate(studyDays: [Self.daysAgo(0, ["cardSeconds": 900])], manager: host)
            #expect(CelebrationCenter.shared.current == nil)
            host.gamificationCelebrationsEnabled = true
            host.gamificationEnabled = false
            CelebrationCenter.shared.evaluate(studyDays: [Self.daysAgo(0, ["cardSeconds": 900])], manager: host)
            #expect(CelebrationCenter.shared.current == nil)
        }
    }

    // MARK: Streak calendar

    @Test func shadeBands() {
        #expect([0, 1, 4, 5, 14, 15, 29, 30].map(StreakShade.level(for:)) == [0, 1, 1, 2, 2, 3, 3, 4])
        #expect([0, 20, 60, 359, 360, 959, 960, 1799, 1800].map(StreakShade.level(forSeconds:))
                == [0, 1, 1, 1, 2, 2, 3, 3, 4])
    }

    @Test func streakLogSumsEachActiveDay() {
        let days = [
            Self.day("2026-11-02", ["cardsReviewed": 5, "storySeconds": 125, "hoerenItems": 2, "cardSeconds": 300]),
            Self.day("2026-11-03", ["newWordsBonus": 10]),            // not study: left out
            Self.day("2026-11-04", ["grammarSeconds": 30]),            // under a minute: left out
            Self.day("2026-11-05", ["gameWordsSolved": 3, "gameSeconds": 90]),
        ]
        let log = StreakLog(days, asOf: Self.noon("2026-11-05"))
        let nov2 = SyncDayKey.dayStart(for: "2026-11-02")!
        // 5 cards + 2 story minutes + 2 Hören items; story seconds count as time too.
        #expect(log.items[nov2] == 9)
        #expect(log.seconds[nov2] == 425)
        #expect(log.items.count == 2)
        #expect(log.streak == 1)
        let metrics = log.metrics(byTime: false)
        #expect(metrics.level(on: Self.noon("2026-11-02")) == 2)
        #expect(metrics.spokenValue(on: Self.noon("2026-11-02")) == "9 items studied, 7 min")
        #expect(metrics.spokenValue(on: Self.noon("2026-11-03")) == "No study")
        #expect(log.metrics(byTime: true).level(on: Self.noon("2026-11-05")) == 1)

        let start = SyncDayKey.dayStart(for: "2026-11-01")!, end = SyncDayKey.dayStart(for: "2026-11-08")!
        let summary = log.timeSummary(from: start, to: end)
        let shared = StudyStreak.timeSummary(days, from: start, to: end)
        #expect(summary.totalSeconds == shared.totalSeconds && summary.activeDays == shared.activeDays)
        #expect(summary.totalSeconds == 515 && summary.activeDays == 2)
    }

    @Test func calendarMaths() {
        let wednesday = Self.noon("2026-11-25")
        #expect(StreakCalendarMath.mondayOfWeek(containing: wednesday) == SyncDayKey.dayStart(for: "2026-11-23"))
        #expect(StreakCalendarMath.mondayOfWeek(containing: Self.noon("2026-11-29")) == SyncDayKey.dayStart(for: "2026-11-23"))

        let week = StreakCalendarMath.summaryRange(.week, weekOffset: -1, monthOffset: 0, now: wednesday)
        #expect(week.start == SyncDayKey.dayStart(for: "2026-11-16") && week.end == SyncDayKey.dayStart(for: "2026-11-23"))
        let month = StreakCalendarMath.summaryRange(.month, weekOffset: 0, monthOffset: -1, now: wednesday)
        #expect(month.start == SyncDayKey.dayStart(for: "2026-10-01") && month.end == SyncDayKey.dayStart(for: "2026-11-01"))
        let quarter = StreakCalendarMath.summaryRange(.threeMonths, weekOffset: 0, monthOffset: 0, now: wednesday)
        #expect(quarter.start == SyncDayKey.dayStart(for: "2026-08-31") && quarter.end == SyncDayKey.dayStart(for: "2026-11-26"))

        // November 2026 starts on a Sunday: six pads, then 30 days.
        let cells = StreakCalendarMath.monthCells(firstOfMonth: SyncDayKey.dayStart(for: "2026-11-01")!)
        #expect(cells.prefix(6).allSatisfy { $0 == nil })
        #expect(cells.count == 36)
        #expect(cells[6] == SyncDayKey.dayStart(for: "2026-11-01"))
    }

    @Test func durationsAsText() {
        #expect([0, 30, 60, 2_220, 3_600, 7_500].map(StudyTimeFormat.long) == ["—", "< 1 min", "1 min", "37 min", "1 h", "2 h 05 min"])
        #expect([0, 30, 2_700, 7_500].map(StudyTimeFormat.short) == ["0m", "<1m", "45m", "2h 05m"])
        #expect([45, 720, 3_900].map(StudyTimeFormat.storyShort) == ["45 s", "12 min", "1 h 05 min"])
    }

    @Test func daySheetFacts() {
        let day = Self.day("2026-11-02", ["cardsReviewed": 20, "cardSeconds": 300, "hoerenItems": 1,
                                          "hoerenSeconds": 600, "grammarSeconds": 30])
        #expect(DayDetailFacts.timeSlices(day).map(\.label) == ["Hören", "Cards", "Grammar"])
        let rows = DayDetailFacts.totals(day)
        #expect(rows.map(\.kind) == [.cards, .hoeren])
        #expect(rows.first?.subtitle == "20 cards reviewed")
        #expect(rows.last?.subtitle == "1 item heard")
        #expect(DayDetailFacts.totals(Self.day("2026-11-03", ["newWordsBonus": 10])).isEmpty)
    }
}
