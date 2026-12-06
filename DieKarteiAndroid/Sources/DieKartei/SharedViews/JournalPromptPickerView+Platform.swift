import SwiftUI

// Android's half of Neuer Aufsatz (JournalPromptPickerView.swift, shared with iOS). The host is
// `AndroidJournalPromptHost` (SchreibenViews.swift).

extension View {
    /// Four segments with "Vom Tutor" wrap on a phone, so the tabs are a menu here.
    func promptTabPickerStyle() -> some View {
        pickerStyle(.menu)
    }
}
