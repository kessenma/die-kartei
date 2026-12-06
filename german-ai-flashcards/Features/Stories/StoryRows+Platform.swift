import SwiftUI

// iOS's half of the story row's per-platform pieces (StoryRows.swift). Android has its own
// StoryRows+Platform.swift with the same names.

/// An illustrated story's cover above its row.
struct StoryRowCover: View {
    let record: StoryImageRecord
    let storyID: UUID
    let accent: Color

    var body: some View {
        StoryIllustrationView(
            record: record,
            storyID: storyID,
            accent: accent,
            maxHeight: 132
        )
        .accessibilityHidden(true)
    }
}

/// The courses a story went to as a handout.
struct StoryRowCourses: View {
    let courses: String

    var body: some View {
        OnCourseLabel(courses: courses)
    }
}
