import Foundation
import SwiftUI
@testable import DieKarteiCore

/// When the first-launch wizard (iOS's `OnboardingWizardView`, shared) shows on Android.
///
/// As on iOS it shows once, ever, gated on `hasSeenOnboardingV2`, which is set *before* it's
/// presented so a crash inside it can't turn it into a nag. The Android-only part is who counts
/// as new: the wizard arrived after people were already using the app, and they must never be
/// sent through it. So at launch, before anything writes a setting, a phone without the flag that
/// shows any sign of earlier use is marked as onboarded: a second launch counted in the database,
/// or any of the settings every earlier version wrote (the level, a tab, a tutor, the appearance).
@MainActor
enum OnboardingGate {
    static let seenKey = "hasSeenOnboardingV2"

    /// Settings earlier versions wrote on first use. `german.level` alone would do: every version
    /// since Settings ▸ Your Level writes it at launch.
    static let earlierUseKeys = [ChatPrefs.levelKey, "level", "hoerenLevel", "menuTab", "tutor.model", "appearance"]

    /// Call once at launch, after the database opens and before anything else writes defaults.
    static func settleAtLaunch(_ defaults: UserDefaults = .standard) {
        guard defaults.object(forKey: seenKey) == nil else { return }
        let usedBefore = AppDatabase.launches > 1
            || earlierUseKeys.contains { defaults.object(forKey: $0) != nil }
        if usedBefore {
            defaults.set(true, forKey: seenKey)
            logger.info("Onboarding: earlier use found, not showing the wizard")
        }
    }

    #if DEBUG
    /// Settings ▸ Developer ▸ Show onboarding again: what iOS's `-onboarding.resetWizard 1` clears —
    /// the flag, the placement check's result, offer and answers, and the level — so the wizard
    /// runs as on a fresh install without clearing the app's data (and its tutor download).
    static func resetForDebug(_ defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: PlacementService.seenKey)
        PlacementService.clear()
        PlacementAttemptStore.deleteAll()
        defaults.removeObject(forKey: ChatPrefs.levelKey)
        defaults.removeObject(forKey: LearnerSettings.declaredKey)
        // Present but false, so the launch check above leaves it alone if the app restarts first.
        defaults.set(false, forKey: seenKey)
    }
    #endif
}

extension View {
    /// Presents the first-launch wizard once, as iOS's `ContentView.offerWizardIfNeeded`: the flag
    /// is written first, the cover follows half a second later.
    func onboardingCover(openModelSettings: @escaping () -> Void) -> some View {
        modifier(OnboardingCover(openModelSettings: openModelSettings))
    }
}

struct OnboardingCover: ViewModifier {
    let openModelSettings: () -> Void
    @AppStorage(OnboardingGate.seenKey) var hasSeen = false
    @State var showing = false

    func body(content: Content) -> some View {
        content
            .onAppear { offerIfNeeded() }
            .onChange(of: hasSeen) { _, _ in offerIfNeeded() }
            .fullScreenCover(isPresented: $showing) {
                OnboardingWizardView(
                    modelManager: LearnerSettings.shared,
                    mlxService: TutorStore.shared,
                    onOpenModelSettings: openModelSettings
                )
            }
    }

    func offerIfNeeded() {
        guard !hasSeen, !showing else { return }
        hasSeen = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 500_000_000)
            showing = true
        }
    }
}
