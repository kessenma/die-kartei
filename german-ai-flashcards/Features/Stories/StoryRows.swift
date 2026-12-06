import SwiftUI

// Shared with the Android app (DieKarteiAndroid/shared_views.txt). Moved out of StoryListView.swift
// and typed on `StudyStoryFacts`, so Android's `StudyStoryRecord`s draw the same rows. The cover
// picture and the course label are per platform (StoryRows+Platform.swift on each side).

// MARK: - Row

struct StoryRow: View {
    let story: any StudyStoryFacts
    /// Total time already spent reading or listening to this story, 0 if it's never been opened.
    let secondsRead: Int
    /// The courses it went to as a handout, if any.
    var courses: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Only illustrated stories pay the extra row height.
            if let cover = story.coverImage {
                StoryRowCover(record: cover, storyID: story.id, accent: story.genre.styleAccent)
            }

            HStack(alignment: .top, spacing: 11) {
                StoryStyleTile(genre: story.genre)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(story.title)
                            .font(.headline)
                            .lineLimit(1)
                        Spacer()
                        CEFRLevelChip(level: story.level)
                    }

                    HStack(spacing: 10) {
                        Label("\(story.wordCount) Wörter", decorativeSystemImage: "text.alignleft")
                        if story.lastStudiedAsListening {
                            Image(systemName: "ear")
                                .spokenAs("Listened")
                        }
                        if let best = story.bestScore {
                            Label("\(best)%", decorativeSystemImage: "checkmark.seal")
                        }
                        if secondsRead > 0 {
                            Label(StoryProgressService.formatShort(secondsRead), decorativeSystemImage: "timer")
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)

                    // The style name rides on the date line rather than the stats line: the tile
                    // beside it is only an icon, and the stats line has no room left on an iPhone.
                    HStack(spacing: 4) {
                        Text(story.genre.label)
                        Text("·")
                        Text(story.createdAt, format: .dateTime.month(.abbreviated).day().year())
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                    if let courses {
                        StoryRowCourses(courses: courses)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

/// The story's style as the same icon-on-gradient art the style gallery uses, at row size. Hidden
/// from VoiceOver because the row already names the style in words.
struct StoryStyleTile: View {
    let genre: StoryGenre

    @Environment(\.appTheme) var appTheme

    var body: some View {
        Image(systemName: genre.systemImage)
            .font(.system(size: 17, weight: .semibold))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(.white)
            .frame(width: 38, height: 38)
            .background(
                genre.styleGradient,
                in: RoundedRectangle(cornerRadius: appTheme.innerRadius(10), style: .continuous)
            )
            .accessibilityHidden(true)
    }
}
