//
//  ModelNudgeBanner.swift
//  german-ai-flashcards
//
//  What a model nudge says and how it looks, moved out of ModelUpgradeNudge.swift so the Android
//  Home shows the same tutor card (it links this file). `ModelUpgradeNudge` (iOS) decides which
//  nudge a screen gets and where its button goes; Android's Home does the same with its tutor
//  store.
//

import SwiftUI

struct ModelNudgeContent {
    var symbol: String
    var tint: Color
    var title: String
    var message: String
    var isDismissible: Bool
    /// Nil while a download is running: the card reports rather than asks.
    var action: String?
    /// Whether to draw the live bar and byte count under the message. Only the in-flight
    /// download sets it — this is the one state where the card's job is to be watched rather
    /// than read, and it is the card the learner lands on after starting a tutor.
    var showsProgress = false
}

@MainActor
extension ModelNudgeContent {
    /// Home's card: a tutor download under way, else the invitation to get one. Nil once a tutor is
    /// on disk, and on a device no tutor fits.
    static func tutor(_ readiness: ModelReadiness, status: (any TutorStatus)?) -> ModelNudgeContent? {
        // A download in flight outranks everything: the learner already said yes.
        if let status, status.isLoading {
            return ModelNudgeContent(
                symbol: "arrow.down.circle.fill",
                tint: (status.loadedModel ?? readiness.fittingTutor)?.theme.accent ?? .accentColor,
                title: "Your tutor is loading",
                message: status.downloadInfo ?? "Downloading your teacher. You can keep using the app.",
                isDismissible: false,
                action: nil,
                showsProgress: true
            )
        }
        guard readiness.canOfferTutor, let tutor = readiness.offerableTutor else { return nil }
        let size = tutor.approximateSizeLabel

        if readiness.appleIntelligence {
            // The app works here, so this is an invitation, not a warning. Apple Intelligence is a
            // glimpse of the app rather than the app: flashcards and basic chat, no stories.
            return ModelNudgeContent(
                symbol: "sparkles",
                tint: .blue,
                title: "Du nutzt Apple Intelligence", // android-copy-ok: only with Apple Intelligence, never on Android
                message: "Good for flashcards and basic chat. Stories need the German teacher, and "
                       + "conversations get much better with it. One download, ~\(size).",
                isDismissible: false,
                action: "See the teacher"
            )
        }
        return ModelNudgeContent(
            symbol: "exclamationmark.triangle.fill",
            tint: .orange,
            title: "Kein Tutor geladen",
            message: "Drills and der · die · das work offline. Everything the AI writes — stories, "
                   + "conversations, flashcards — needs a teacher. One download, ~\(size).",
            isDismissible: false,
            action: "Get the teacher"
        )
    }

}

/// The `supersessionBanner` shape from Settings, so a notice reads the same wherever it turns up.
struct ModelNudgeBanner: View {
    let content: ModelNudgeContent
    /// The tutor's runtime, for the live bar while a download runs. Only Home passes it.
    var status: (any TutorStatus)?
    /// The action button ("Get the teacher"): where it goes is the host's call.
    var onAction: () -> Void
    var onDismiss: () -> Void = {}

    @Environment(\.appTheme) var appTheme

    /// The live bar, and the bytes beneath it.
    ///
    /// The bar is drawn only once the fraction is real — same rule `ModelDownloadStrip` follows.
    /// A determinate bar pinned at zero while a download connects reads as a stall, which is
    /// exactly the wrong thing to tell someone who just committed to five gigabytes.
    @ViewBuilder var progress: some View {
        if let status, status.isLoading {
            VStack(alignment: .leading, spacing: 3) {
                if let fraction = status.downloadProgress, fraction > 0 {
                    ProgressView(value: fraction)
                        .controlSize(.mini)
                } else {
                    ProgressView()
                        .controlSize(.mini)
                }
                if let bytes = status.downloadBytesInfo {
                    Text(bytes)
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 3)
        }
    }

    /// `innerRadius` and not `cornerRadius`: the latter is the *card* token and would swallow a
    /// shape this small (Sanft's 20pt on a 10pt corner is a blob).
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: content.symbol)
                .foregroundStyle(content.tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(content.title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(content.message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if content.showsProgress {
                    progress
                }
                if let action = content.action {
                    Button(action, action: onAction)
                        .font(.caption)
                        .fontWeight(.medium)
                        .buttonStyle(.borderless)
                        .padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
            if content.isDismissible {
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .padding(4)
                        .spokenAs("Dismiss")
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .background(
            content.tint.opacity(0.10),
            in: RoundedRectangle(cornerRadius: appTheme.innerRadius(10))
        )
    }
}
