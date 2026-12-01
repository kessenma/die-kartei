@testable import DieKarteiCore
import SwiftUI

// Android's half of the shared history rows (iOS: History/KasusHistoryRows+Platform.swift, which
// reads a tutor-written story's title from SwiftData). Android has no tutor-written Kasus stories
// yet, so a round's title comes from the story bank or the unit alone.

extension KasusRoundRow {
    func generatedStoryTitle(_ id: String) -> String? { nil }
}

extension KasusRoundDetailView {
    func generatedStoryTitle(_ id: String) -> String? { nil }
}
