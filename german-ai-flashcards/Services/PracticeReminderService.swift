import Foundation
import SwiftData

/// Schedules the learner's opt-in practice reminders. Each enabled `ReminderCheckpoint` becomes one
/// pending local notification timed from the last time they practiced *anything* (a card review,
/// grammar drill, or conversation — whatever's most recent in `StudyDay`). Rescheduling is
/// idempotent: it clears the whole set first, so calling it on every app foreground/background keeps
/// the ladder anchored to the real last-practice date. Practicing moves that date forward, which
/// moves every reminder forward, so an active learner never actually sees one.
enum PracticeReminderService {
    /// Re-derive the reminder ladder from the learner's current settings and last-practice date.
    @MainActor
    static func refresh(context: ModelContext, modelManager: any ReminderHost) async {
        await reschedule(
            lastActivity: latestActivityDate(in: context),
            enabled: modelManager.practiceRemindersEnabled,
            checkpoints: modelManager.practiceReminderCheckpoints
        )
    }

    static func reschedule(lastActivity: Date?, enabled: Bool, checkpoints: Set<ReminderCheckpoint>) async {
        // Always clear the full set first, so a disabled or edited config never leaves stragglers.
        LocalNotificationService.cancel(ids: ReminderCheckpoint.allCases.map(\.notificationID))
        // The rules (which checkpoints, when, nudged into the day) are shared with Android:
        // PracticeReminderPlan.swift.
        for reminder in PracticeReminderPlan.reminders(lastActivity: lastActivity, enabled: enabled,
                                                       checkpoints: checkpoints) {
            await LocalNotificationService.schedule(
                id: reminder.checkpoint.notificationID,
                title: reminder.checkpoint.notificationTitle,
                body: reminder.checkpoint.notificationBody,
                at: reminder.fireDate
            )
        }
    }

    @MainActor
    private static func latestActivityDate(in context: ModelContext) -> Date? {
        var descriptor = FetchDescriptor<StudyDay>(sortBy: [SortDescriptor(\.lastActivityAt, order: .reverse)])
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first?.lastActivityAt
    }
}
