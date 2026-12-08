import Foundation
import SkipFuse
@testable import DieKarteiCore
import SwiftUI

/// A logger for the DieKartei module.
let logger: Logger = Logger(subsystem: "com.kessenma.diekartei", category: "DieKartei")

/// The shared top-level view for the app, loaded from the platform-specific App delegates below.
///
/// The default implementation merely loads the `ContentView` for the app and logs a message.
/* SKIP @bridge */public struct DieKarteiRootView : View {
    /* SKIP @bridge */public init() {
        // The shared services read the Goethe lists etc. from this module's resources.
        AppResources.bundle = Bundle.module
        // The shared code's settings are this app's (Skip's SharedPreferences store), not its
        // package's own separate UserDefaults file.
        SharedDefaults.store = UserDefaults.standard
        AppDatabase.open()
        // The voice chosen in Settings ▸ Voice, before anything speaks.
        VoiceChoice.applyAtLaunch()
        // Before anything below writes a setting: a phone that used the app before the wizard
        // existed counts as onboarded (Onboarding.swift).
        OnboardingGate.settleAtLaunch()
        // iOS keeps the learner's level under `german.level`; Android's level picker wrote only
        // its own key before, so carry that over once.
        if UserDefaults.standard.string(forKey: ChatPrefs.levelKey) == nil {
            UserDefaults.standard.set(UserDefaults.standard.string(forKey: "level") ?? GoetheLevel.a1.rawValue,
                                      forKey: ChatPrefs.levelKey)
        }
    }

    public var body: some View {
        ContentView()
            .task {
                logger.info("Skip app logs are viewable in the Xcode console for iOS; Android logs can be viewed in Studio or using adb logcat")  // android-copy-ok: a developer log
                // Debug builds: `parakeet.debugProbe` runs the WAV probe (ParakeetViews.swift).
                ParakeetProbe.runAtLaunchIfAsked()
            }
    }
}

/// Global application delegate functions.
///
/// These functions can update a shared observable object to communicate app state changes to interested views.
/* SKIP @bridge */public final class DieKarteiAppDelegate : Sendable {
    /* SKIP @bridge */public static let shared = DieKarteiAppDelegate()

    private init() {
    }

    /* SKIP @bridge */public func onInit() {
        logger.debug("onInit")
    }

    /* SKIP @bridge */public func onLaunch() {
        logger.debug("onLaunch")
    }

    /* SKIP @bridge */public func onResume() {
        logger.debug("onResume")
        // Practice reminders re-plan when the app comes and goes (iOS: on scene phase active and
        // background): coming back picks up settings and permission, leaving captures today's study.
        Task { @MainActor in PracticeReminders.refresh() }
    }

    /* SKIP @bridge */public func onPause() {
        logger.debug("onPause")
        Task { @MainActor in
            AppDatabase.checkpoint()
            PracticeReminders.refresh()
        }
    }

    /* SKIP @bridge */public func onStop() {
        logger.debug("onStop")
    }

    /* SKIP @bridge */public func onDestroy() {
        logger.debug("onDestroy")
    }

    /* SKIP @bridge */public func onLowMemory() {
        logger.debug("onLowMemory")
    }
}
