import SwiftUI

// Android's half of the shared setup sections (`ConversationSetupSections.swift`): the screens the
// sections link to (iOS's file has the same names). Android-only.

/// The phrase library. Android's doesn't pre-tag new phrases to the scenario it was opened from.
struct PhraseLibraryDestination: View {
    var anchorScenario: ConversationScenario? = nil

    var body: some View {
        PhraseLibraryView()
    }
}

/// Settings ▸ Voice.
struct VoiceSettingsDestination: View {
    var body: some View {
        VoiceSettingsView()
    }
}

extension View {
    /// The type picker: a menu on Android, where Material's four segments would wrap „From Decks“.
    func conversationTypePickerStyle() -> some View {
        pickerStyle(.menu)
    }
}
