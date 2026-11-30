import SwiftUI

// Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews).

/// The look of a Settings row: the pane's icon and title, its summary trailing in grey, or the
/// download badge while the model row's model downloads or loads. Each app works out the summary
/// and the badge from its own state (`SettingsPaneRow` here; Android's Settings tab).
struct SettingsPaneLabel: View {
    let pane: SettingsPane
    let summary: String?
    var showsBadge = false
    /// The download's progress for the badge's pie; nil spins (connecting, loading into memory).
    var badgeProgress: Double? = nil

    var body: some View {
        HStack {
            Label(pane.title, decorativeSystemImage: pane.systemImage)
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
}
