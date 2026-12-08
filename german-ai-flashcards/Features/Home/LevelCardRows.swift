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

/// The level card: a star in the rank's colour, "Level N · Rang" with the English rank under it,
/// the bar to the next level and today's XP when there is any. The English rank has its own line
/// so the title never needs an ellipsis ("Sprachfreund (Language…", UI_POLISH.md Phase 5).
struct LevelCardLabel: View {
    let level: LearnerLevel
    let todayXP: Int

    var body: some View {
        // At big text the star and today's XP share the top line, the words the full width.
        RowOrStack(fillsGap: false) {
            Image(systemName: "star.fill")
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(level.rank.tint, in: Circle())
                .accessibilityHidden(true)
        } content: {
            VStack(alignment: .leading, spacing: 3) {
                WholeWordsText("Level \(level.level) · \(level.rank.germanName)")
                    .themedLabel(.subheadline, size: 15)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                Text(level.rank.englishName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ProgressView(value: level.progress)
                    .tint(level.rank.tint)
            }
        } trailing: {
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

    /// `-home.debugGoalSweep 1` (DEBUG; on Android a `home.debugGoalSweep` boolean in Skip's
    /// defaults.xml): the ring alone steps 20 % → 60 % → 100 % → 20 % every 2.5 s, so its fill can be
    /// recorded on both apps without studying (UI_POLISH.md Phase M4). Always nil in release. Not
    /// under `#if DEBUG`: Skip's bridge doesn't see state declared there, so writes wouldn't redraw.
    @State var debugRing: Double? = nil

    var progress: Double {
        ExperienceService.dailyGoalProgress(todaySeconds: todaySeconds, goalMinutes: goalMinutes)
    }

    var ringProgress: Double { debugRing ?? progress }

    var body: some View {
        HStack(spacing: 12) {
            DailyGoalRing(progress: ringProgress, met: ringProgress >= 1)
                .frame(width: 38, height: 38)
                #if DEBUG
                .task { await runDebugSweep() }
                #endif
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: BilingualLabel.text("Tagesziel · Daily Goal"))
                    .themedLabel(.subheadline, size: 15)
                    .fontWeight(.semibold)
                Text(ExperienceService.dailyGoalCaption(todaySeconds: todaySeconds, goalMinutes: goalMinutes))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if progress >= 1 {
                Text(verbatim: BilingualLabel.text("Geschafft! · Done!"))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.green)
            }
        }
        .padding(.vertical, 4)
    }

    #if DEBUG
    func runDebugSweep() async {
        guard SharedDefaults.store.bool(forKey: "home.debugGoalSweep") else { return }
        let steps = [0.2, 0.6, 1.0]
        var i = 0
        debugRing = steps[0]
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if Task.isCancelled { break }
            i = (i + 1) % steps.count
            debugRing = steps[i]
        }
    }
    #endif
}

// MARK: - Daily goal ring

/// The Apple-Watch-style ring: fills clockwise with today's minutes, closes into a check.
struct DailyGoalRing: View {
    let progress: Double
    let met: Bool
    /// Android: the fill being drawn. SkipUI drew a trim whose value only arrives from the parent in
    /// one jump (recorded, UI_POLISH.md M4), so there the ring copies `progress` into this state
    /// inside `withAnimation`, which it does animate. Unused on iOS.
    @State var drawn: Double? = nil

    var fill: Double {
        #if os(Android)
        drawn ?? progress
        #else
        progress
        #endif
    }

    var closed: Bool {
        #if os(Android)
        drawn.map { $0 >= 1 } ?? met
        #else
        met
        #endif
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(ThemeSystemColor.tertiaryFill, lineWidth: 4.5)
            Circle()
                .trim(from: 0, to: max(0.02, min(1, fill)))
                .stroke(closed ? Color.green : Color.orange,
                        style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                #if os(Android)
                .onAppear { drawn = progress }
                .onChange(of: progress) { _, new in
                    withAnimation(Motion.spring(duration: 0.6)) { drawn = new }
                }
                #else
                .animation(Motion.spring(duration: 0.6), value: progress)
                #endif
            if closed {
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
