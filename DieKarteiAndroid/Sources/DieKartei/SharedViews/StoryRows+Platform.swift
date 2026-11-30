@testable import DieKarteiCore
import SwiftUI

// Android's half of the story row's per-platform pieces (iOS's StoryRows.swift, linked). iOS has
// its own StoryRows+Platform.swift with the same names.

/// An illustrated story's cover above its row. Android has no story pictures yet (none are drawn
/// here and nothing syncs), so there is never one to show.
struct StoryRowCover: View {
    let record: StoryImageRecord
    let storyID: UUID
    let accent: Color

    var body: some View {
        EmptyView()
    }
}

/// The courses a story went to as a handout. Android has no courses yet.
struct StoryRowCourses: View {
    let courses: String

    var body: some View {
        EmptyView()
    }
}
