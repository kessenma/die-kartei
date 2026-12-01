import SwiftUI

// iOS's half of the shared setup sections (`ConversationSetupSections.swift`): the screens the
// sections link to, which Android has its own versions of (its file has the same names).

/// The phrase library, optionally opened from a scenario (new phrases are pre-tagged to it).
struct PhraseLibraryDestination: View {
    var modelManager: MLXModelManager
    var mlxService: MLXGenerationService
    var anchorScenario: ConversationScenario? = nil

    var body: some View {
        PhraseLibraryView(modelManager: modelManager, mlxService: mlxService, anchorScenario: anchorScenario)
    }
}

/// Settings ▸ Voice.
struct VoiceSettingsDestination: View {
    var modelManager: MLXModelManager

    var body: some View {
        VoiceSettingsView(modelManager: modelManager)
    }
}

extension View {
    /// The type picker: segments on iOS.
    func conversationTypePickerStyle() -> some View {
        pickerStyle(.segmented)
    }
}
