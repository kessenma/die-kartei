import Foundation
import GermanVoice
@testable import DieKarteiCore
@testable import KarteiStore

/// Android's practice reminders: the shared plan (PracticeReminderPlan.swift, iOS's rules) from the
/// settings and the study log, scheduled as GermanVoice `BackgroundWork` reminder jobs, one slot per
/// checkpoint. Like iOS's `PracticeReminderService.refresh` it clears every slot first, so calling it
/// when the app comes and goes keeps the ladder anchored to the last practice.
@MainActor
enum PracticeReminders {
    /// Re-derives the scheduled reminders. `lastActivity` defaults to the study log's newest
    /// activity (iOS: the newest `StudyDay.lastActivityAt`).
    @discardableResult
    static func refresh(lastActivity: Date? = nil, now: Date = Date()) -> [PracticeReminderPlan.Reminder] {
        let last: Date?
        if let lastActivity {
            last = lastActivity
        } else {
            // Android can call onResume before the root view has opened the database: then there's
            // nothing to plan from yet. (Read the records here rather than through StudyLog.shared,
            // which, made before the database opens, would stay without its store.)
            guard let records = AppDatabase.records else { return [] }
            last = records.records(StudyDayRecord.self).map(\.lastActivityAt).max()
        }
        let settings = LearnerSettings.shared
        let work = BackgroundWork.shared
        for checkpoint in ReminderCheckpoint.allCases {
            work.cancelReminder(slot(checkpoint))
        }
        let reminders = PracticeReminderPlan.reminders(lastActivity: last,
                                                       enabled: settings.practiceRemindersEnabled,
                                                       checkpoints: settings.practiceReminderCheckpoints,
                                                       now: now)
        logger.info("PracticeReminders: \(reminders.count) planned, last practice \(String(describing: last))")
        for reminder in reminders {
            let delay = Int64(reminder.fireDate.timeIntervalSince(now) * 1000)
            let scheduled = work.scheduleReminder(slot(reminder.checkpoint),
                                                  title: reminder.checkpoint.notificationTitle,
                                                  body: reminder.checkpoint.notificationBody,
                                                  delayMillis: delay,
                                                  earliestHour: PracticeReminderPlan.earliestHour,
                                                  latestHour: PracticeReminderPlan.latestHour)
            if !scheduled {
                logger.error("PracticeReminders: could not schedule \(reminder.checkpoint.rawValue)")
            }
        }
        return reminders
    }

    /// The checkpoint's job slot (its place in the ladder).
    static func slot(_ checkpoint: ReminderCheckpoint) -> Int {
        ReminderCheckpoint.allCases.firstIndex(of: checkpoint) ?? 0
    }
}
