import SwiftUI

/// Where each `SettingsPane` (its cases, groups, titles and icons are in `SettingsPaneCatalog.swift`,
/// shared with the Android app) exists on this platform, what its row says and what it opens.
extension SettingsPane {
    /// Whether this pane exists on this platform and in this build.
    var isAvailable: Bool {
        switch self {
        case .keyboard: !ThisDevice.isMac
        case .writingHelper: ThisDevice.isMac
        case .developer: ScreenshotSeeding.isAvailable
        default: true
        }
    }

    static func panes(in group: Group) -> [SettingsPane] {
        allCases.filter { $0.group == group && $0.isAvailable }
    }

    /// The pane a deep link asks for.
    init(route: SettingsRoute) {
        switch route {
        case .model: self = .model
        case .cards: self = .flashcards
        case .memory: self = .memory
        case .sync: self = .sync
        case .voice: self = .voice
        case .help: self = .help
        case .appearance: self = .appearance
        }
    }

    // MARK: - Summaries

    /// The short grey text at the end of the row, or nil for none.
    @MainActor
    func summary(modelManager: MLXModelManager, appTheme: AppTheme) -> String? {
        switch self {
        case .sync:
            let sync = SyncManager.shared
            guard sync.isEnabled, sync.refusalReason == nil else { return "Off" }
            if sync.account == .noAccount { return "Not signed in" }
            return sync.engineBusy ? "Syncing…" : "On"
        case .appearance:
            return appTheme.label
        case .reminders:
            // "Off", or the enabled checkpoints shortest-first.
            return PracticeReminderPlan.summary(enabled: modelManager.practiceRemindersEnabled,
                                                checkpoints: modelManager.practiceReminderCheckpoints)
        case .keyboard:
            return GermanKeyboard.summary
        case .gamification:
            return ExperienceService.settingsSummary(enabled: modelManager.gamificationEnabled,
                                                     goalMinutes: modelManager.dailyGoalMinutes)
        case .level:
            // The anchor every level picker opens at.
            return "\(modelManager.germanLevel.rawValue) · \(modelManager.germanLevel.englishLabel)"
        case .memory:
            // How many crashes stand in the log, or the event count.
            let events = MemoryDiagnostics.events
            guard !events.isEmpty else { return nil }
            let crashes = events.filter { $0.kind == .unexpectedTermination || $0.kind == .crashReport }.count
            if crashes > 0 { return crashes == 1 ? "1 crash" : "\(crashes) crashes" }
            return events.count == 1 ? "1 event" : "\(events.count) events"
        case .whatsNew:
            return WhatsNew.current.map { $0.isUnreleased ? "In progress" : "v\($0.version)" }
        case .developer:
            return ScreenshotDataSeeder.seededAt == nil ? nil : "Seeded"
        case .voice:
            // Chosen voices this device hasn't downloaded, usually picked on another device.
            let missing = VoiceSetup.shared.missing.count
            return missing == 0 ? nil : "\(missing) to download"
        case .writingHelper, .flashcards, .conversation, .stories, .model, .help, .sources, .feedback:
            return nil
        }
    }

    // MARK: - Destinations

    @MainActor @ViewBuilder
    func destination(modelManager: MLXModelManager, mlxService: MLXGenerationService) -> some View {
        switch self {
        case .sync: ICloudSyncSettingsView()
        case .appearance: ThemePickerView()
        case .reminders: ReminderSettingsView(modelManager: modelManager)
        case .voice: VoiceSettingsView(modelManager: modelManager)
        case .keyboard:
            #if os(iOS)
            KeyboardSettingsView()
            #else
            EmptyView()
            #endif
        case .writingHelper:
            #if os(macOS)
            MacWritingHelperSettingsView()
            #else
            EmptyView()
            #endif
        case .gamification: GamificationSettingsView(modelManager: modelManager)
        case .level: LevelSettingsView(modelManager: modelManager)
        case .flashcards: FlashcardsSettingsScreen(modelManager: modelManager)
        case .conversation: ConversationSettingsScreen(modelManager: modelManager, mlxService: mlxService)
        case .stories: StoriesSettingsScreen(modelManager: modelManager)
        case .model: ModelSettingsScreen(modelManager: modelManager, mlxService: mlxService)
        case .memory: MemorySettingsView()
        case .help: HelpDocsScreen()
        case .whatsNew: WhatsNewView(current: WhatsNew.current)
        case .sources: SourcesView()
        case .feedback: FeedbackScreen(loadedModelName: mlxService.currentModel?.rawValue)
        case .developer: DeveloperSettingsView(modelManager: modelManager, mlxService: mlxService)
        }
    }
}

/// A settings row: the pane's icon and title, its summary trailing in grey, and on the model row
/// the download badge while a model downloads or loads.
struct SettingsPaneRow: View {
    let pane: SettingsPane
    @Bindable var modelManager: MLXModelManager
    var mlxService: MLXGenerationService
    /// Read here rather than passed in, so the Appearance row follows a theme change at once.
    @AppStorage(AppTheme.defaultsKey) private var appTheme: AppTheme = .klar

    var body: some View {
        // The look is `SettingsPaneLabel`, which the Android app's Settings shares.
        SettingsPaneLabel(
            pane: pane,
            summary: pane.summary(modelManager: modelManager, appTheme: appTheme),
            showsBadge: pane == .model && mlxService.isLoading,
            badgeProgress: mlxService.downloadProgress
        )
    }
}
