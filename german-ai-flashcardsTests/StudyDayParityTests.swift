//
//  StudyDayParityTests.swift
//  german-ai-flashcardsTests
//
//  iOS's `StudyDay` runs the shared study-day rules (`StudyDayCounts.swift`) that Android's
//  `StudyDayRecord` runs: the same activity lands in the same counters on both, and every counter
//  the row has is one sync carries.
//

import Foundation
import SwiftData
import Testing
@testable import Die_Kartei

@MainActor
@Suite struct StudyDayParityTests {
    @Test func everyCounterIsMappedOnce() {
        #expect(Set(StudyDay.counters.keys) == Set(SyncKinds.studyDayCounterFields))
        #expect(StudyDay.counters.count == SyncKinds.studyDayCounterFields.count)
    }

    static let activities: [(StudyActivity, Int)] = [
        (.cards(5), 90), (.grammar(3), 40), (.conversation, 0), (.storyReading(120), 0),
        (.storyQuestions(2), 30), (.games(4), 60), (.drawing(1), 20), (.writing(20), 0),
        (.sheetWords(8), 0), (.hoeren(6), 45),
    ]

    /// `StudyLogService.record` on iOS and `StudyDayRecord.add` (Android) produce the same payload.
    @Test func bothAppsCountTheSameDay() throws {
        let context = ModelContext(ModelContainer.inMemory([StudyDay.self]))
        let dayStart = Calendar.current.startOfDay(for: Date())
        var record = StudyDayRecord(dayStart: dayStart)
        for (activity, seconds) in Self.activities {
            StudyLogService.record(activity, seconds: seconds, in: context)
            record.add(StudyDayTally.increments(for: activity, seconds: seconds), at: Date())
        }
        StudyLogService.recordTime(.conversation, seconds: 75, in: context)
        record.add(StudyDayTally.increments(time: .conversation, seconds: 75), at: Date())
        StudyLogService.recordNewWords(3, in: context)
        record.add(["newWordsIntroduced": 3], at: nil)

        let day = try #require(try context.fetch(FetchDescriptor<StudyDay>()).first)
        var ios = StudyDayCodec.known(day)
        var android = record.payload
        // Stamped a moment apart; everything else must match.
        ios["lastActivityAt"] = nil
        android["lastActivityAt"] = nil
        #expect(ios == android)
        #expect(day.hasActivity && record.hasActivity)
        #expect(day.totalSeconds == record.totalSeconds)
        #expect(StudyLogService.currentStreak([day]) == StudyStreak.currentStreak([record]))
    }

    /// XP, the level and the goal ring read iOS's row and Android's record the same way.
    @Test func bothAppsEarnTheSameXP() throws {
        let context = ModelContext(ModelContainer.inMemory([StudyDay.self]))
        let dayStart = Calendar.current.startOfDay(for: Date())
        var record = StudyDayRecord(dayStart: dayStart)
        for (activity, seconds) in Self.activities {
            StudyLogService.record(activity, seconds: seconds, in: context)
            record.add(StudyDayTally.increments(for: activity, seconds: seconds), at: Date())
        }
        let day = try #require(try context.fetch(FetchDescriptor<StudyDay>()).first)
        // 5 cards, 3×2 grammar, 10 chat, 2×5 questions, 4 game words, 1 drawn, 2 per 20 written,
        // 8 sheet words, 6 Hören items, and 6 whole minutes (120 read + 285 timed seconds).
        #expect(ExperienceService.xp(for: day) == 5 + 6 + 10 + 10 + 4 + 1 + 2 + 8 + 6 + 6)
        #expect(ExperienceService.xp(for: day) == ExperienceService.xp(for: record))
        #expect(ExperienceService.level(for: [day]) == ExperienceService.level(for: [record]))
        #expect(ExperienceService.todaySeconds([day]) == ExperienceService.todaySeconds([record]))
    }

    /// The streak calendar and its day sheet read iOS's row and Android's record the same way.
    @Test func bothAppsDrawTheSameCalendar() throws {
        let context = ModelContext(ModelContainer.inMemory([StudyDay.self]))
        let dayStart = Calendar.current.startOfDay(for: Date())
        var record = StudyDayRecord(dayStart: dayStart)
        for (activity, seconds) in Self.activities {
            StudyLogService.record(activity, seconds: seconds, in: context)
            record.add(StudyDayTally.increments(for: activity, seconds: seconds), at: Date())
        }
        let day = try #require(try context.fetch(FetchDescriptor<StudyDay>()).first)
        let ios = StreakLog([day]), android = StreakLog([record])
        // The calendar's old sum on iOS: cards, grammar, chats, story questions and minutes,
        // Schreibblatt words, Hören items.
        let items = day.cardsReviewed + day.grammarExercises + day.conversations + day.storyQuestions
            + day.storyMinutes + day.sheetWordsWritten + day.hoerenItems
        #expect(ios.items[dayStart] == items)
        #expect(ios.items == android.items && ios.seconds == android.seconds && ios.streak == android.streak)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: dayStart)!
        let summary = ios.timeSummary(from: dayStart, to: tomorrow)
        let old = StudyLogService.timeSummary([day], from: dayStart, to: tomorrow)
        #expect(summary.totalSeconds == old.totalSeconds && summary.activeDays == old.activeDays)
        #expect(DayDetailFacts.timeSlices(day) == DayDetailFacts.timeSlices(record))
        #expect(DayDetailFacts.totals(day) == DayDetailFacts.totals(record))
    }

    /// Android files a read lesson under the same id and step iOS checks (`drillDone(.lesson)`).
    @Test func lessonRoundsUseTheIOSIds() {
        for key in ["akkusativ", "dativ", "reflexiv"] {
            #expect(KasusRoundRecord.lessonStoryID(topicKey: key) == KasusRoundStep.lesson.roundID(topicKey: key))
        }
        #expect(KasusRoundRecord.lessonStep == KasusRoundStep.lesson.rawValue)
    }

    /// Android's Wortschatz settings are iOS's.
    @Test func wortschatzSessionsArePlannedOnce() {
        let plan = WortschatzSessionPlan.choose(due: Array(1...50), fresh: Array(100...130), newBudget: 15,
                                                sessionCap: 40, shuffle: { $0 })
        #expect(plan.due == Array(1...40))
        #expect(plan.fresh.isEmpty)
        let light = WortschatzSessionPlan.choose(due: [1, 2], fresh: Array(100...130), newBudget: 15,
                                                 sessionCap: 40, shuffle: { $0 })
        #expect(light.fresh == Array(100...114))
    }

    /// The box's "known" (shared with Android) is the pyramid's learned rule.
    @Test func wortschatzKnownIsThePyramidsRule() {
        #expect(WortschatzService.knownIntervalDays == PyramidService.matureIntervalDays)
        #expect(WortschatzService.knownRepetitions == PyramidService.provenRepetitions)
    }
}
