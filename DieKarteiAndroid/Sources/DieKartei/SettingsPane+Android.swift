@testable import DieKarteiCore
import SwiftUI

// Where each `SettingsPane` (the shared list: SettingsPaneCatalog.swift) exists on Android, what
// its row says and what it opens. iOS has the same pieces in `SettingsPane.swift`.

extension SettingsPane {
    /// Whether the pane has a screen on Android.
    var isAvailable: Bool {
        switch self {
        case .appearance, .reminders, .voice, .level, .flashcards, .conversation, .gamification, .model, .help,
             .whatsNew, .sources, .feedback:
            true
        case .sync, .keyboard, .writingHelper, .stories, .memory, .developer:
            false
        }
    }

    static func panes(in group: Group) -> [SettingsPane] {
        allCases.filter { $0.group == group && $0.isAvailable }
    }

    /// iOS's panes Android doesn't have yet, for the Settings footer. The Mac's writing helper and
    /// iOS's screenshot data aren't missing from a phone.
    static var notOnAndroid: [SettingsPane] {
        allCases.filter { !$0.isAvailable && $0 != .writingHelper && $0 != .developer }
    }

    /// The short grey text at the end of the row, or nil for none (iOS's `summary`).
    @MainActor
    func summary(appearance: String, level: CEFRLevel) -> String? {
        switch self {
        case .appearance: AppearanceSettingsView.label(appearance)
        case .reminders:
            PracticeReminderPlan.summary(enabled: LearnerSettings.shared.practiceRemindersEnabled,
                                         checkpoints: LearnerSettings.shared.practiceReminderCheckpoints)
        case .voice: VoiceChoice.summary
        case .level: "\(level.rawValue) · \(level.englishLabel)"
        case .gamification:
            ExperienceService.settingsSummary(enabled: LearnerSettings.shared.gamificationEnabled,
                                              goalMinutes: LearnerSettings.shared.dailyGoalMinutes)
        case .whatsNew: WhatsNew.current.map { $0.isUnreleased ? "In progress" : "v\($0.version)" }
        default: nil
        }
    }

    @MainActor @ViewBuilder
    func destination() -> some View {
        switch self {
        case .appearance: AppearanceSettingsView()
        case .reminders: ReminderSettingsView(modelManager: LearnerSettings.shared)
        case .voice: VoiceSettingsView()
        case .level: LevelSettingsView(modelManager: LearnerSettings.shared)
        case .flashcards: FlashcardsSettingsView()
        case .conversation: ConversationSettingsView()
        case .gamification: GamificationSettingsView(modelManager: LearnerSettings.shared)
        case .model: TutorModelView()
        case .help: HelpDocsScreen()
        case .whatsNew: WhatsNewView(current: WhatsNew.current)
        case .sources: SourcesView()
        case .feedback: FeedbackScreen(loadedModelName: TutorStore.shared.loadedModel?.rawValue)
        default: EmptyView()
        }
    }
}
