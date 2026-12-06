import SwiftUI

// Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews).

/// The look of a Settings row: the pane's icon and title, its summary trailing in grey, or the
/// download badge while the model row's model downloads or loads. Each app works out the summary
/// and the badge from its own state (`SettingsPaneRow` here; Android's Settings tab).
///
/// When the title and the summary don't fit side by side (big text), the summary drops under the
/// title instead of being cut ("A1 ·", "In") or squeezing the title until it breaks inside a word
/// ("A ppearance"). UI_POLISH.md Phase 5.
struct SettingsPaneLabel: View {
    let pane: SettingsPane
    let summary: String?
    var showsBadge = false
    /// The download's progress for the badge's pie; nil spins (connecting, loading into memory).
    var badgeProgress: Double? = nil

    @Environment(\.dynamicTypeSize) var dynamicTypeSize

    var body: some View {
        // At big text always stacked: on iOS a List row's ViewThatFits kept picking the side-by-side
        // layout for short summaries ("Off", "System") although the title then broke.
        if TextFit.isBig(dynamicTypeSize) {
            stacked
        } else {
            ViewThatFits(in: .horizontal) {
                sideBySide
                stacked
            }
        }
    }

    var sideBySide: some View {
        HStack {
            label(summaryBelow: false)
            Spacer(minLength: 8)
            if showsBadge {
                DownloadBadge(progress: badgeProgress)
            } else if let summary {
                Text(summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    var stacked: some View {
        HStack {
            label(summaryBelow: true)
            if showsBadge {
                Spacer(minLength: 8)
                DownloadBadge(progress: badgeProgress)
            }
        }
    }

    /// The icon and title, with the summary under the title when `summaryBelow`. Side by side the
    /// title is one plain line (so `ViewThatFits` measures all of it); stacked it wraps between
    /// words only (at iOS's accessibility sizes "Gamification" is wider than the row).
    func label(summaryBelow: Bool) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                if summaryBelow {
                    WholeWordsText(pane.title)
                } else {
                    Text(pane.title)
                }
                if summaryBelow, !showsBadge, let summary {
                    Text(summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } icon: {
            Image(systemName: pane.systemImage)
                .accessibilityHidden(true)
        }
    }
}
