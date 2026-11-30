import Foundation
import Observation
import SkipFuse
@testable import DieKarteiCore

/// The learner's level, haptics and chosen tutor as the shared placement check and onboarding
/// wizard read and set them (iOS keeps these on `MLXModelManager`; OnboardingHost.swift), the
/// gamification switches Settings ▸ Gamification sets (GamificationHost.swift), and the practice
/// reminders Settings ▸ Reminders sets (PracticeReminderPlan.swift).
///
/// The values live in the app's defaults under iOS's keys, where the Android screens' own
/// `@AppStorage` reads them too; this class only adds the typed access and tells observers when it
/// wrote. Setting the level also sets the level the Goethe screens (A1–B1) and Hören open at, as
/// Settings ▸ Your Level always did here.
@MainActor
@Observable
final class LearnerSettings: OnboardingLearner, GamificationHost, ReminderHost {
    static let shared = LearnerSettings()

    /// Bumped on every write, so views reading through this class redraw.
    private var revision = 0

    private var defaults: UserDefaults { UserDefaults.standard }

    var germanLevel: CEFRLevel {
        get {
            _ = revision
            return CEFRLevel(rawValue: defaults.string(forKey: ChatPrefs.levelKey) ?? "") ?? .a2
        }
        set {
            defaults.set(newValue.rawValue, forKey: ChatPrefs.levelKey)
            defaults.set(Date(), forKey: Self.levelSetAtKey)
            defaults.set((GoetheLevel(rawValue: newValue.rawValue) ?? .b1).rawValue, forKey: Self.goetheLevelKey)
            defaults.set(newValue.rawValue, forKey: Self.hoerenLevelKey)
            revision += 1
        }
    }

    var germanLevelIsDeclared: Bool {
        get {
            _ = revision
            return defaults.bool(forKey: Self.declaredKey)
        }
        set {
            defaults.set(newValue, forKey: Self.declaredKey)
            defaults.set(Date(), forKey: Self.levelSetAtKey)
            revision += 1
        }
    }

    var hapticFeedbackMode: HapticFeedbackMode {
        _ = revision
        return HapticFeedbackMode(rawValue: defaults.string(forKey: "hapticFeedbackMode") ?? "") ?? .all
    }

    /// The tutor chosen on Model & Downloads (`TutorStore.selectedID`).
    var selectedMLXModel: MLXModel {
        get { TutorStore.shared.selected ?? .hero }
        set { TutorStore.shared.selectedID = newValue.rawValue }
    }

    // MARK: Gamification (iOS's keys and defaults: every switch on, a 10-minute goal)

    var gamificationEnabled: Bool {
        get { flag(GamificationPrefs.enabledKey) }
        set { setFlag(newValue, GamificationPrefs.enabledKey) }
    }

    var dailyGoalMinutes: Int {
        get {
            _ = revision
            return ExperienceService.validDailyGoal(defaults.integer(forKey: GamificationPrefs.dailyGoalKey))
        }
        set {
            defaults.set(newValue, forKey: GamificationPrefs.dailyGoalKey)
            revision += 1
        }
    }

    var gamificationCelebrationsEnabled: Bool {
        get { flag(GamificationPrefs.celebrationsKey) }
        set { setFlag(newValue, GamificationPrefs.celebrationsKey) }
    }

    var gamificationBadgesEnabled: Bool {
        get { flag(GamificationPrefs.badgesKey) }
        set { setFlag(newValue, GamificationPrefs.badgesKey) }
    }

    var gamificationPyramidEnabled: Bool {
        get { flag(GamificationPrefs.pyramidKey) }
        set { setFlag(newValue, GamificationPrefs.pyramidKey) }
    }

    var gamificationRememberProbeEnabled: Bool {
        get { flag(GamificationPrefs.rememberProbeKey) }
        set { setFlag(newValue, GamificationPrefs.rememberProbeKey) }
    }

    // MARK: Stories (iOS's keys and defaults: on)

    /// Reading time counts toward the day and the streak (iOS `storyTimeCountsTowardStreak`).
    var storyTimeCountsTowardStreak: Bool {
        get { flag("storyTimeCountsTowardStreak") }
        set { setFlag(newValue, "storyTimeCountsTowardStreak") }
    }

    /// Story words and fixes go to the coach's memory (iOS `storyFeedsCoach`).
    var storyFeedsCoach: Bool {
        get { flag("storyFeedsCoach") }
        set { setFlag(newValue, "storyFeedsCoach") }
    }

    // MARK: Practice reminders (iOS's keys and defaults: off, with 3 days · 1 week · 1 month ready)

    var practiceRemindersEnabled: Bool {
        get {
            _ = revision
            return defaults.bool(forKey: ReminderPrefs.enabledKey)
        }
        set {
            defaults.set(newValue, forKey: ReminderPrefs.enabledKey)
            revision += 1
        }
    }

    var practiceReminderCheckpointsRaw: String {
        get {
            _ = revision
            return defaults.string(forKey: ReminderPrefs.checkpointsKey) ?? ReminderCheckpoint.defaultRaw
        }
        set {
            defaults.set(newValue, forKey: ReminderPrefs.checkpointsKey)
            revision += 1
        }
    }

    var practiceReminderCheckpoints: Set<ReminderCheckpoint> {
        get { ReminderCheckpoint.set(fromRaw: practiceReminderCheckpointsRaw) }
        set { practiceReminderCheckpointsRaw = ReminderCheckpoint.raw(newValue) }
    }

    /// A switch that is on until the learner turns it off.
    private func flag(_ key: String) -> Bool {
        _ = revision
        return defaults.object(forKey: key) == nil ? true : defaults.bool(forKey: key)
    }

    private func setFlag(_ value: Bool, _ key: String) {
        defaults.set(value, forKey: key)
        revision += 1
    }

    // iOS's keys (MLXModelManager), and the Android screens' own two.
    static let declaredKey = "german.level.declared"
    static let levelSetAtKey = "german.level.setAt"
    static let goetheLevelKey = "level"
    static let hoerenLevelKey = "hoerenLevel"
}
