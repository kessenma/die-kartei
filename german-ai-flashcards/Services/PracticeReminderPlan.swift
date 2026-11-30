//
//  PracticeReminderPlan.swift
//  german-ai-flashcards
//
//  The practice reminders' rules, shared with the Android app (DieKarteiCore): the checkpoints,
//  the settings they live in, and when each reminder fires. Each app schedules the result its own
//  way: iOS as local notifications (`PracticeReminderService`), Android as jobs that post a
//  notification (`PracticeReminders`, GermanVoice's `BackgroundWork`).
//

import Foundation

/// One "you haven't practiced in a while" checkpoint, measured from the learner's most recent
/// activity. Turning several on builds an escalating ladder — the gaps grow, so the reminders get
/// *less* frequent the longer someone's been away rather than nagging every day.
nonisolated enum ReminderCheckpoint: String, CaseIterable, Identifiable, Comparable {
    case day
    case threeDays
    case week
    case twoWeeks
    case month

    var id: String { rawValue }

    /// How long after the last practice this checkpoint fires.
    var interval: TimeInterval {
        let day: TimeInterval = 24 * 60 * 60
        switch self {
        case .day:       return 1  * day
        case .threeDays: return 3  * day
        case .week:      return 7  * day
        case .twoWeeks:  return 14 * day
        case .month:     return 30 * day
        }
    }

    /// The Settings row label.
    var title: String {
        switch self {
        case .day:       return "1 day"
        case .threeDays: return "3 days"
        case .week:      return "1 week"
        case .twoWeeks:  return "2 weeks"
        case .month:     return "1 month"
        }
    }

    /// Stable identifier so rescheduling *replaces* (never duplicates) this checkpoint's reminder.
    var notificationID: String { "practice-reminder-\(rawValue)" }

    var notificationTitle: String {
        switch self {
        case .day, .threeDays: return "Time for some German?"
        case .week, .twoWeeks: return "Your German is waiting"
        case .month:           return "Ready for a fresh start?"
        }
    }

    var notificationBody: String {
        switch self {
        case .day:       return "A few cards today keeps everything fresh. Guten Tag!"
        case .threeDays: return "It's been a few days. Five quick minutes gets you back on track."
        case .week:      return "A week away? Pick up right where you left off."
        case .twoWeeks:  return "It's been two weeks. One short session brings it back fast."
        case .month:     return "It's been a month. No pressure, one small session is a great restart."
        }
    }

    static func < (lhs: ReminderCheckpoint, rhs: ReminderCheckpoint) -> Bool {
        lhs.interval < rhs.interval
    }

    /// The ladder a learner starts with: flipping the switch on is useful straight away.
    static let defaultRaw = [ReminderCheckpoint.threeDays, .week, .month].map(\.rawValue).joined(separator: ",")

    /// The stored form, comma-joined raw values.
    static func set(fromRaw raw: String) -> Set<ReminderCheckpoint> {
        Set(raw.split(separator: ",").compactMap { ReminderCheckpoint(rawValue: String($0)) })
    }

    static func raw(_ checkpoints: Set<ReminderCheckpoint>) -> String {
        checkpoints.map(\.rawValue).sorted().joined(separator: ",")
    }
}

/// The reminder settings as Settings ▸ Reminders reads and sets them. iOS: `MLXModelManager`.
/// Android: `LearnerSettings`. Both keep them in the app's defaults under `ReminderPrefs`' keys,
/// per device (not synced), as on iOS.
@MainActor
protocol ReminderHost: AnyObject {
    /// The master switch, off until the learner turns it on.
    var practiceRemindersEnabled: Bool { get set }
    /// The enabled checkpoints as stored (`ReminderCheckpoint.raw`).
    var practiceReminderCheckpointsRaw: String { get set }
    var practiceReminderCheckpoints: Set<ReminderCheckpoint> { get set }
}

/// The defaults keys (iOS's `MLXModelManager` names).
nonisolated enum ReminderPrefs {
    static let enabledKey = "practiceRemindersEnabled"
    static let checkpointsKey = "practiceReminderCheckpointsRaw"
}

/// When the reminders fire. Each enabled checkpoint is one reminder, timed from the last time the
/// learner practiced *anything* (the newest `lastActivityAt` in the study log), nudged into the
/// day. Practicing moves that date forward, which moves every reminder forward, so an active
/// learner never actually sees one.
nonisolated enum PracticeReminderPlan {
    /// Reminders are nudged into this local-time window so one never buzzes overnight.
    static let earliestHour = 9
    static let latestHour = 21

    struct Reminder: Equatable {
        let checkpoint: ReminderCheckpoint
        let fireDate: Date
    }

    /// The reminders to schedule, soonest first: none when off or with no checkpoint, and only
    /// those still ahead of `now`. With no practice yet the ladder starts at `now`, so enabling
    /// reminders still does something.
    static func reminders(lastActivity: Date?, enabled: Bool, checkpoints: Set<ReminderCheckpoint>,
                          now: Date = Date(), calendar: Calendar = .current) -> [Reminder] {
        guard enabled, !checkpoints.isEmpty else { return [] }
        let baseline = lastActivity ?? now
        return checkpoints
            .map { Reminder(checkpoint: $0,
                            fireDate: daytimeAdjusted(baseline.addingTimeInterval($0.interval), calendar: calendar)) }
            .filter { $0.fireDate > now }
            .sorted { $0.fireDate < $1.fireDate }
    }

    /// Shift a fire time into the `[earliestHour, latestHour)` window so reminders arrive during the
    /// day, never at 3am. It only ever moves a time *later* (to the morning), so a reminder never
    /// lands before its checkpoint has actually elapsed.
    static func daytimeAdjusted(_ date: Date, calendar: Calendar = .current) -> Date {
        let hour = calendar.component(.hour, from: date)
        guard hour < earliestHour || hour >= latestHour else { return date }
        let base = hour >= latestHour ? (calendar.date(byAdding: .day, value: 1, to: date) ?? date) : date
        return calendar.date(bySettingHour: earliestHour, minute: 0, second: 0, of: base) ?? date
    }

    /// The Settings row's grey text: "Off", or the enabled checkpoints shortest-first.
    static func summary(enabled: Bool, checkpoints: Set<ReminderCheckpoint>) -> String {
        guard enabled else { return "Off" }
        guard !checkpoints.isEmpty else { return "On" }
        return checkpoints.sorted().map(\.title).joined(separator: " · ")
    }
}
