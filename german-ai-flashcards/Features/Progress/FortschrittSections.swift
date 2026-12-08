//
//  FortschrittSections.swift
//  german-ai-flashcards
//
//  The Fortschritt screen's level and badge sections, apart from the screen that reads the stores
//  (FortschrittView on each side). Both apps compile this file; the numbers come from
//  `ExperienceService` and the badges from `AchievementService` (shared).
//

import SwiftUI

/// „Dein Level · Your Level“: the rank, total XP, today's XP and the bar to the next level.
struct FortschrittLevelSection: View {
    let level: LearnerLevel
    let todayXP: Int

    var body: some View {
        Section {
            HStack(spacing: 14) {
                Image(systemName: "star.fill")
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(level.rank.tint, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Level \(level.level) · \(level.rank.germanName)")
                        .themedLabel(.headline, size: 18)
                    Text(level.rank.englishName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    Text("\(level.totalXP) XP")
                        .themedNumber(20)
                        .foregroundStyle(.primary)
                    if todayXP > 0 {
                        Text("+\(todayXP) today")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.green)
                    }
                }
            }
            .padding(.vertical, 4)

            VStack(alignment: .leading, spacing: 6) {
                ProgressView(value: level.progress)
                    .tint(level.rank.tint)
                Text("\(level.xpIntoLevel) / \(level.xpForNextLevel) XP to Level \(level.level + 1)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)
        } header: {
            Text(verbatim: BilingualLabel.text("Dein Level · Your Level")).themedSectionHeader()
        } footer: {
            Text("XP is earned for everything: reviewing cards, drills, stories, conversations — and every minute you stick with it.")
                .font(.caption2)
        }
        .themedListRow()
    }
}

/// „Abzeichen · Badges“: the 16 badges, earned in colour, the rest grey.
struct BadgeGridSection: View {
    let states: [AchievementService.State]

    let columns = [
        GridItem(.flexible()),
        GridItem(.flexible()),
        GridItem(.flexible()),
    ]

    var body: some View {
        Section {
            #if os(Android)
            // SkipUI draws nothing for a LazyVGrid inside a List row: rows of three instead.
            VStack(spacing: 14) {
                ForEach(0..<((states.count + 2) / 3), id: \.self) { row in
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(0..<3, id: \.self) { column in
                            let i = row * 3 + column
                            if i < states.count {
                                BadgeCell(state: states[i])
                            } else {
                                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 6)
            #else
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(states) { state in
                    BadgeCell(state: state)
                }
            }
            .padding(.vertical, 6)
            #endif
        } header: {
            Text(verbatim: BilingualLabel.text("Abzeichen · Badges")).themedSectionHeader()
        } footer: {
            Text("Badges come from real milestones — streaks, mastered words, perfect rounds. Earned in color, still waiting in grey.")
                .font(.caption2)
        }
        .themedListRow()
    }
}

/// One badge in the grid: earned = its accent on a filled circle; unearned = grey outline,
/// dimmed icon, no date. Tapping an earned badge names the date.
struct BadgeCell: View {
    let state: AchievementService.State

    @State var showingDate = false

    var body: some View {
        Button {
            if state.isEarned { showingDate = true }
        } label: {
            VStack(spacing: 6) {
                Image(systemName: state.achievement.systemImage)
                    .font(.title3)
                    .foregroundStyle(state.isEarned ? .white : .secondary)
                    .frame(width: 52, height: 52)
                    .background(
                        state.isEarned ? state.achievement.accent : ThemeSystemColor.tertiaryFill,
                        in: Circle()
                    )
                    .accessibilityHidden(true)
                Text(state.achievement.germanTitle)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(state.isEarned ? .primary : .secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text(state.achievement.englishSubtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(state.achievement.germanTitle)
        .accessibilityHint(state.isEarned ? "Earned" : "Not yet earned — \(state.achievement.englishSubtitle)")
        .alert(state.achievement.germanTitle, isPresented: $showingDate) {
            Button("OK") {}
        } message: {
            if let date = state.earnedAt {
                Text("\(state.achievement.englishSubtitle)\n\nEarned \(date.formatted(date: .abbreviated, time: .omitted))")
            }
        }
    }
}

// MARK: - Dein Weg

/// The Dein Weg row on Fortschritt (the link into the journey timeline).
struct JourneyTeaserLabel: View {
    var body: some View {
        HStack(spacing: 12) {
            BauhausIcon(assetName: "pyramid-icon-weiterbauen",
                        fallbackSystemImage: "point.topleft.down.to.point.bottomright.curvepath",
                        fallbackTint: .orange,
                        fallbackBackground: Color.orange.opacity(0.14),
                        size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: BilingualLabel.text("Dein Weg · Your Journey"))
                    .themedLabel(.subheadline, size: 15)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                Text("Where you started, what you've conquered, how far you've come")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
