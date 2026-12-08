import SwiftUI

/// "You're on a lesser tier; here's what the better one gives you, and here's the way there."
///
/// One component with three variants rather than three lookalikes, because that sentence is the
/// whole of what Home, the conversation setup and the flashcard options each needed to say. They
/// differ in the claim, not the shape.
///
/// Two rules every variant obeys:
///
/// * **Never pitch a download this device can't use.** Onboarding learned this the hard way — a
///   hard-wired hero meant a 4 GB phone was offered a 5 GB model it could never load — so a variant
///   that can't be satisfied here renders nothing at all.
/// * **Point somewhere real.** Before `SettingsRouter` existed, ten places in the app printed
///   "go to Settings → Model" as plain text with no way to get there. Every nudge here is a button.
struct ModelUpgradeNudge: View {
    enum Kind: String {
        /// Home. No tutor downloaded — either nothing at all, or Apple Intelligence only.
        case tutor
        /// Conversation setup, when the picked model is the built-in one.
        case chatQuality
        /// Wherever pictures are made, when the image model isn't on disk.
        case pictures
    }

    let kind: Kind

    /// Only Home passes this, so the card can become a progress line while a download runs. The
    /// other two sit on screens where a download is not the subject.
    var mlxService: MLXGenerationService?

    @Environment(\.appTheme) private var appTheme
    @Environment(\.scenePhase) private var scenePhase
    /// Optional so previews and any host that hasn't got one still render.
    @Environment(SettingsRouter.self) private var router: SettingsRouter?

    /// `MLXModel.isDownloaded` reads the filesystem and publishes nothing, so nothing here would
    /// ever notice a finished download. Bumping this re-reads it. Same trick `ModelSettingsView`
    /// uses with its `cacheRefreshID`.
    @State private var refreshID = UUID()

    /// Dismissed for good. The two in-feature nudges sit on screens people use daily, so they have
    /// to be silenceable; the Home card is not dismissible and has no key.
    @AppStorage private var dismissed: Bool

    /// Heute: one line (symbol, title, the action) under the plan instead of the full card. A running
    /// download still shows the card, whose job then is the progress bar.
    var compact = false

    init(kind: Kind, mlxService: MLXGenerationService? = nil, compact: Bool = false) {
        self.kind = kind
        self.mlxService = mlxService
        self.compact = compact
        _dismissed = AppStorage(wrappedValue: false, "nudge.\(kind.rawValue).dismissed")
    }

    private var readiness: ModelReadiness {
        _ = refreshID
        return ModelReadiness.current
    }

    var body: some View {
        if let content = content(for: readiness), compact, let action = content.action, !content.showsProgress {
            Button { router?.route = .model } label: {
                HStack(spacing: 10) {
                    Image(systemName: content.symbol)
                        .foregroundStyle(content.tint)
                        .accessibilityHidden(true)
                    Text(content.title)
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer(minLength: 6)
                    Text(action)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.tint)
                        .lineLimit(1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onAppear { refreshID = UUID() }
            .onChange(of: scenePhase) { refreshID = UUID() }
            .onChange(of: mlxService?.isLoading) { refreshID = UUID() }
        } else if let content = content(for: readiness) {
            ModelNudgeBanner(
                content: content,
                status: mlxService,
                onAction: { router?.route = .model },
                onDismiss: { withAnimation { dismissed = true } }
            )
            .onAppear { refreshID = UUID() }
            .onChange(of: scenePhase) { refreshID = UUID() }
            .onChange(of: mlxService?.isLoading) { refreshID = UUID() }
        }
    }

    // MARK: - What to say

    private func content(for readiness: ModelReadiness) -> ModelNudgeContent? {
        guard !dismissed else { return nil }
        switch kind {
        case .tutor:    return .tutor(readiness, status: mlxService)
        case .chatQuality: return chatContent(readiness)
        case .pictures: return picturesContent(readiness)
        }
    }

    // The tutor card's wording is `ModelNudgeContent.tutor` (ModelNudgeBanner.swift), shared with
    // the Android Home.

    private func chatContent(_ readiness: ModelReadiness) -> ModelNudgeContent? {
        // Conversations are deliberately not gated on a tutor: someone who hasn't downloaded one
        // can still practise. This offers the upgrade rather than blocking the feature.
        guard readiness.canOfferTutor, let tutor = readiness.offerableTutor else { return nil }
        return ModelNudgeContent(
            symbol: "wand.and.stars",
            tint: tutor.theme.accent,
            title: "Want more natural conversations?",
            message: "On-device Siri intelligence handles basic German well. For richer vocabulary "
                   + "and more natural phrasing, download one of the models fine-tuned for this app "
                   + "(~\(tutor.approximateSizeLabel)).",
            isDismissible: true,
            action: "See the models"
        )
    }

    private func picturesContent(_ readiness: ModelReadiness) -> ModelNudgeContent? {
        guard !readiness.hasImageModel else { return nil }
        if PictureSource.current == .cloud {
            return ModelNudgeContent(
                symbol: "photo.on.rectangle.angled",
                tint: .purple,
                title: "Add pictures to your cards",
                message: "Connect your OpenRouter account to draw a picture for each card in the "
                       + "cloud, at a cent or a few a picture.",
                isDismissible: true,
                action: "Connect OpenRouter"
            )
        }
        return ModelNudgeContent(
            symbol: "photo.on.rectangle.angled",
            tint: .purple,
            title: "Add pictures to your cards",
            message: "An optional \(ImageGenModel.current.downloadSizeLabel) download draws a picture "
                   + "for each card, on your \(ThisDevice.name). Nothing is sent anywhere.",
            isDismissible: true,
            action: "Get the picture model"
        )
    }
}
