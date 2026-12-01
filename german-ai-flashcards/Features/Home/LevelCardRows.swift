//
//  LevelCardRows.swift
//  german-ai-flashcards
//
//  The rows of Home's Fortschritt section, apart from the section that reads the log: the level
//  card's label (rank, progress to next, "+N heute") and the Tagesziel row with its ring. Both
//  apps compile this file; iOS's `LevelCardSection` feeds it from SwiftData, Android's from its
//  study log. The numbers come from `ExperienceService` (shared).
//

import SwiftUI

/// The level card: a star in the rank's colour, "Level N · Rang (Rank)", the bar to the next level
/// and today's XP when there is any.
struct LevelCardLabel: View {
    let level: LearnerLevel
    let todayXP: Int

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "star.fill")
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(level.rank.tint, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("Level \(level.level) · \(level.rank.germanName) (\(level.rank.englishName))")
                    .themedLabel(.subheadline, size: 15)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                ProgressView(value: level.progress)
                    .tint(level.rank.tint)
            }
            if todayXP > 0 {
                Text("+\(todayXP)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.green)
            }
        }
        .padding(.vertical, 4)
    }
}

/// The Tagesziel row: the ring, today's minutes against the goal, "Geschafft!" once it closes.
struct DailyGoalRow: View {
    let todaySeconds: Int
    let goalMinutes: Int

    var progress: Double {
        ExperienceService.dailyGoalProgress(todaySeconds: todaySeconds, goalMinutes: goalMinutes)
    }

    var body: some View {
        HStack(spacing: 12) {
            DailyGoalRing(progress: progress, met: progress >= 1)
                .frame(width: 38, height: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text("Tagesziel · Daily Goal")
                    .themedLabel(.subheadline, size: 15)
                    .fontWeight(.semibold)
                Text(ExperienceService.dailyGoalCaption(todaySeconds: todaySeconds, goalMinutes: goalMinutes))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if progress >= 1 {
                Text("Geschafft! · Done!")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.green)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Daily goal ring

/// The Apple-Watch-style ring: fills clockwise with today's minutes, closes into a check.
struct DailyGoalRing: View {
    let progress: Double
    let met: Bool

    var body: some View {
        ZStack {
            Circle()
                .stroke(ThemeSystemColor.tertiaryFill, lineWidth: 4.5)
            Circle()
                .trim(from: 0, to: max(0.02, min(1, progress)))
                .stroke(met ? Color.green : Color.orange,
                        style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.6), value: progress)
            if met {
                Image(systemName: "checkmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.green)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Daily goal")
        .accessibilityValue("\(Int((min(1, progress) * 100).rounded())) percent")
    }
}
