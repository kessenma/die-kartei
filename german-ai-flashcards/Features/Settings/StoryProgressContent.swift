//
//  StoryProgressContent.swift
//  german-ai-flashcards
//
//  The “Reading progress” screen's content, over `StoryReadingFacts` / `StoryQuizFacts`, so
//  Android's records show the same screen. Moved out of StoryProgressView.swift (which keeps the
//  SwiftData queries) unchanged. Linked into the Android app (shared_views.txt).
//

import SwiftUI

/// What story study has actually added up to, from the reading stretches (newest first) and the
/// finished quizzes.
struct StoryProgressContent: View {
    var sessions: [any StoryReadingFacts]
    var attempts: [any StoryQuizFacts]

    static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMMd")
        return f
    }()

    var summary: StoryProgressService.Summary {
        StoryProgressService.summary(sessions: sessions, attempts: attempts)
    }

    var levels: [StoryProgressService.LevelSlice] {
        StoryProgressService.levelSlices(sessions: sessions, attempts: attempts)
    }

    var body: some View {
        Group {
            if summary.hasAnything {
                List {
                    timeSection
                    comprehensionSection
                    levelSection
                    recentSection
                }
                .themedListScreen()
            } else {
                ContentUnavailableView(
                    "No story study yet",
                    systemImage: "book.pages",
                    description: Text("Read or listen to a story and your time, questions, and accuracy show up here.")
                )
            }
        }
    }

    // MARK: - Sections

    var timeSection: some View {
        let s = summary
        return Section {
            statRow("Time with stories", StoryProgressService.formatShort(s.totalSeconds), icon: "timer")
            statRow("Stories read", "\(s.storiesRead)", icon: "book.pages")
            if s.wordsRead > 0 {
                statRow("Words read or heard", "about \(s.wordsRead.formatted()) · \(s.wordsReadThisWeek.formatted()) this week",
                        icon: "text.alignleft")
            }
            statRow("Sessions", "\(s.sessionCount)", icon: "clock.arrow.circlepath")
            statRow("Longest sitting", StoryProgressService.formatShort(s.longestSessionSeconds), icon: "hourglass")
            if s.totalSeconds > 0 {
                statRow("Listening", "\(Int((s.listeningShare * 100).rounded()))% of your time", icon: "ear")
            }
            if s.dayStreak > 0 {
                statRow("Story streak", "\(s.dayStreak) day\(s.dayStreak == 1 ? "" : "s")", icon: "flame.fill", tint: .orange)
            }
        } header: {
            Text("Time")
                .themedSectionHeader()
        } footer: {
            Text("Days with any story activity: \(s.activeDays). Reading time is measured only while a story is open and the app is in front.")
                .font(.caption2)
        }
        .themedListRow()
    }

    var comprehensionSection: some View {
        let s = summary
        return Section {
            if s.quizCount == 0 {
                Text("No questions answered yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                statRow("Questions answered", "\(s.questionsAnswered)", icon: "checklist")
                statRow("Correct", "\(s.questionsCorrect) · \(s.accuracy)%", icon: "checkmark.seal")
                statRow("Quizzes finished", "\(s.quizCount)", icon: "flag.checkered")
                if s.perfectQuizzes > 0 {
                    statRow("Perfect runs", "\(s.perfectQuizzes)", icon: "star.fill", tint: .yellow)
                }
                if s.listeningQuizCount > 0 {
                    statRow("Answered from listening", "\(s.listeningQuizCount)", icon: "ear")
                }
            }
            if s.lookups > 0 || s.wordsSaved > 0 {
                statRow("Words looked up", "\(s.lookups)", icon: "character.book.closed")
                statRow("Words saved", "\(s.wordsSaved)", icon: "tray.and.arrow.down")
            }
        } header: {
            Text("Comprehension")
                .themedSectionHeader()
        } footer: {
            Text("Words you save while reading — and the fixes on written answers — flow into the coach's memory when that hand-off is on.")
                .font(.caption2)
        }
        .themedListRow()
    }

    @ViewBuilder
    var levelSection: some View {
        if levels.count > 1 || (levels.first?.questionsAnswered ?? 0) > 0 {
            Section {
                ForEach(levels) { slice in
                    HStack(spacing: 12) {
                        CEFRLevelChip(level: slice.level)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(StoryProgressService.formatShort(slice.seconds))
                                .font(.subheadline)
                            if slice.questionsAnswered > 0 {
                                Text("\(slice.questionsAnswered) questions · \(slice.accuracy)% correct")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                    }
                    .padding(.vertical, 2)
                }
            } header: {
                Text("By level")
                    .themedSectionHeader()
            }
            .themedListRow()
        }
    }

    @ViewBuilder
    var recentSection: some View {
        if !sessions.isEmpty {
            Section {
                ForEach(Array(sessions.prefix(15).enumerated()), id: \.offset) { _, session in
                    HStack(spacing: 12) {
                        Image(systemName: session.wasListening ? "ear" : "book.pages")
                            .foregroundStyle(.pink)
                            .frame(width: 22)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(session.storyTitle)
                                .font(.subheadline)
                                .lineLimit(1)
                            Text(Self.dateFormatter.string(from: session.date) + " · " + StoryProgressService.formatShort(session.seconds))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        CEFRLevelChip(level: session.level)
                    }
                    .padding(.vertical, 2)
                }
            } header: {
                Text("Recent sessions")
                    .themedSectionHeader()
            }
            .themedListRow()
        }
    }

    func statRow(_ title: String, _ value: String, icon: String, tint: Color = .pink) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(tint)
                .frame(width: 22)
                .accessibilityHidden(true)
            Text(title)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }
}
