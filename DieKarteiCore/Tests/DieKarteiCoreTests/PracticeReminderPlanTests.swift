import Foundation
import Testing
@testable import DieKarteiCore

/// The practice reminders' rules (PracticeReminderPlan.swift), as both apps schedule them.
@Suite struct PracticeReminderPlanTests {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return c
    }

    static func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    @Test func offOrEmptyPlansNothing() {
        let now = Self.date(10, 12)
        #expect(PracticeReminderPlan.reminders(lastActivity: now, enabled: false, checkpoints: [.day],
                                               now: now, calendar: Self.calendar).isEmpty)
        #expect(PracticeReminderPlan.reminders(lastActivity: now, enabled: true, checkpoints: [],
                                               now: now, calendar: Self.calendar).isEmpty)
    }

    @Test func eachCheckpointCountsFromTheLastPracticeSoonestFirst() {
        let last = Self.date(10, 14, 30)
        let plan = PracticeReminderPlan.reminders(lastActivity: last, enabled: true,
                                                  checkpoints: [.month, .day, .week],
                                                  now: Self.date(10, 15), calendar: Self.calendar)
        #expect(plan.map(\.checkpoint) == [.day, .week, .month])
        #expect(plan.first?.fireDate == Self.date(11, 14, 30))
    }

    @Test func nightTimesMoveToNineInTheMorning() {
        let cal = Self.calendar
        #expect(PracticeReminderPlan.daytimeAdjusted(Self.date(12, 3), calendar: cal) == Self.date(12, 9))
        #expect(PracticeReminderPlan.daytimeAdjusted(Self.date(12, 22), calendar: cal) == Self.date(13, 9))
        #expect(PracticeReminderPlan.daytimeAdjusted(Self.date(12, 21), calendar: cal) == Self.date(13, 9))
        #expect(PracticeReminderPlan.daytimeAdjusted(Self.date(12, 20, 59), calendar: cal) == Self.date(12, 20, 59))
        #expect(PracticeReminderPlan.daytimeAdjusted(Self.date(12, 9), calendar: cal) == Self.date(12, 9))
    }

    @Test func passedRemindersAreDroppedAndNoHistoryStartsNow() {
        // Practiced five days ago: the 1-day and 3-day reminders are over, a week is still ahead.
        let now = Self.date(15, 12)
        let plan = PracticeReminderPlan.reminders(lastActivity: Self.date(10, 12), enabled: true,
                                                  checkpoints: [.day, .threeDays, .week],
                                                  now: now, calendar: Self.calendar)
        #expect(plan.map(\.checkpoint) == [.week])
        // Nothing practiced yet: the ladder starts now.
        let fresh = PracticeReminderPlan.reminders(lastActivity: nil, enabled: true, checkpoints: [.day],
                                                   now: now, calendar: Self.calendar)
        #expect(fresh.first?.fireDate == Self.date(16, 12))
    }

    @Test func storedFormAndSummary() {
        #expect(ReminderCheckpoint.set(fromRaw: ReminderCheckpoint.defaultRaw) == [.threeDays, .week, .month])
        #expect(ReminderCheckpoint.raw([.week, .day]) == "day,week")
        #expect(ReminderCheckpoint.set(fromRaw: "day,nonsense,") == [.day])
        #expect(PracticeReminderPlan.summary(enabled: false, checkpoints: [.day]) == "Off")
        #expect(PracticeReminderPlan.summary(enabled: true, checkpoints: []) == "On")
        #expect(PracticeReminderPlan.summary(enabled: true, checkpoints: [.month, .day]) == "1 day · 1 month")
    }
}
