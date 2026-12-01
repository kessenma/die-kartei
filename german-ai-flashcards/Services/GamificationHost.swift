//
//  GamificationHost.swift
//  german-ai-flashcards
//
//  The game layer's settings as Settings ▸ Gamification reads and sets them, as a protocol so the
//  same view file runs in both apps. iOS: `MLXModelManager`. Android: `LearnerSettings`. Both keep
//  the values in the app's defaults under the keys below. They aren't synced: each device has its
//  own switches, as on iOS. XP and levels need no setting; they are read off the study log
//  (`ExperienceService`).
//

import Foundation

/// The master switch, the daily goal and the per-feature switches. Gamification settings also
/// offer the placement check, so the host is a placement learner too.
@MainActor
protocol GamificationHost: PlacementLearner {
    /// Off hides every gamified surface; nothing stops accruing.
    var gamificationEnabled: Bool { get set }
    /// Minutes behind the Tagesziel ring, one of `ExperienceService.dailyGoalOptions`.
    var dailyGoalMinutes: Int { get set }
    var gamificationCelebrationsEnabled: Bool { get set }
    var gamificationBadgesEnabled: Bool { get set }
    var gamificationPyramidEnabled: Bool { get set }
    var gamificationRememberProbeEnabled: Bool { get set }
}

/// The defaults keys (iOS's `MLXModelManager` names). Every switch is on until set.
nonisolated enum GamificationPrefs {
    static let enabledKey = "gamificationEnabled"
    static let dailyGoalKey = "dailyGoalMinutes"
    static let celebrationsKey = "gamificationCelebrationsEnabled"
    static let badgesKey = "gamificationBadgesEnabled"
    static let pyramidKey = "gamificationPyramidEnabled"
    static let rememberProbeKey = "gamificationRememberProbeEnabled"
}
