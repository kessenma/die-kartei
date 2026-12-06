import SwiftUI
import SwiftData

/// "Reading progress" — what story study has actually added up to. Read-only, computed straight
/// from the `StoryReadingSession` / `StoryQuizAttempt` rows via `StoryProgressService`, so it
/// stays in step with the streak calendar (both read the same events). The content is shared with
/// Android (`StoryProgressContent`).
struct StoryProgressView: View {
    @Query(sort: \StoryReadingSession.date, order: .reverse) private var sessions: [StoryReadingSession]
    @Query(sort: \StoryQuizAttempt.date, order: .reverse) private var attempts: [StoryQuizAttempt]

    var body: some View {
        StoryProgressContent(sessions: sessions, attempts: attempts)
            .navigationTitle("Reading Progress")
            .navigationBarTitleDisplayMode(.inline)
    }
}
