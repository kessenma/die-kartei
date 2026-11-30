import Foundation
import Observation
import SkipFuse
@testable import DieKarteiCore

/// The learner's level, haptics and chosen tutor as the shared placement check and onboarding
/// wizard read and set them (iOS keeps these on `MLXModelManager`; OnboardingHost.swift).
///
/// The values live in the app's defaults under iOS's keys, where the Android screens' own
/// `@AppStorage` reads them too; this class only adds the typed access and tells observers when it
/// wrote. Setting the level also sets the level the Goethe screens (A1–B1) and Hören open at, as
/// Settings ▸ Your Level always did here.
@MainActor
@Observable
final class LearnerSettings: OnboardingLearner {
    static let shared = LearnerSettings()

    /// Bumped on every write, so views reading through this class redraw.
    private var revision = 0

    private var defaults: UserDefaults { UserDefaults.standard }

    var germanLevel: CEFRLevel {
        get {
            _ = revision
            return CEFRLevel(rawValue: defaults.string(forKey: ChatPrefs.levelKey) ?? "") ?? .a2
        }
        set {
            defaults.set(newValue.rawValue, forKey: ChatPrefs.levelKey)
            defaults.set(Date(), forKey: Self.levelSetAtKey)
            defaults.set((GoetheLevel(rawValue: newValue.rawValue) ?? .b1).rawValue, forKey: Self.goetheLevelKey)
            defaults.set(newValue.rawValue, forKey: Self.hoerenLevelKey)
            revision += 1
        }
    }

    var germanLevelIsDeclared: Bool {
        get {
            _ = revision
            return defaults.bool(forKey: Self.declaredKey)
        }
        set {
            defaults.set(newValue, forKey: Self.declaredKey)
            defaults.set(Date(), forKey: Self.levelSetAtKey)
            revision += 1
        }
    }

    var hapticFeedbackMode: HapticFeedbackMode {
        _ = revision
        return HapticFeedbackMode(rawValue: defaults.string(forKey: "hapticFeedbackMode") ?? "") ?? .all
    }

    /// The tutor chosen on Model & Downloads (`TutorStore.selectedID`).
    var selectedMLXModel: MLXModel {
        get { TutorStore.shared.selected ?? .hero }
        set { TutorStore.shared.selectedID = newValue.rawValue }
    }

    // iOS's keys (MLXModelManager), and the Android screens' own two.
    static let declaredKey = "german.level.declared"
    static let levelSetAtKey = "german.level.setAt"
    static let goetheLevelKey = "level"
    static let hoerenLevelKey = "hoerenLevel"
}
