import Foundation
import Testing
@testable import DieKarteiCore

/// The launch's restore + preload decision after a bad end (docs/research/CRASHES-2026-12.md ▸ C).
/// Shared with Android, which will take the same rule when it gets the screen restore.
struct NavLaunchPlanTests {
    @Test func cleanEndRestoresTheTrail() {
        let plan = NavRestore.launchPlan(enabled: true, lastRestoreUnsettled: false, previous: .clean)
        #expect(plan.screens == .lastTrail)
        #expect(plan.preloadsTutor)
        #expect(!plan.dropsTrail)
    }

    @Test func badEndOpensTheTabRootAndLoadsNothingAhead() {
        for previous in [PreviousSessionEnd(closedWhileInUse: true, interruptedLoad: false),
                         PreviousSessionEnd(closedWhileInUse: false, interruptedLoad: true)] {
            let plan = NavRestore.launchPlan(enabled: true, lastRestoreUnsettled: false, previous: previous)
            #expect(plan.screens == .tabRoot)
            #expect(plan.dropsTrail)
            #expect(!plan.preloadsTutor)
        }
    }

    @Test func preloadRuleHonoursTheSession() {
        var s = TutorPreloadRule.State(enabled: true, isOnDisk: true, isLoaded: false, isLoading: false,
                                       isGenerating: false, picturesBusy: false, fitsBudget: true,
                                       isSystemModel: false)
        #expect(TutorPreloadRule.shouldPreload(s))
        s.sessionAllows = false
        #expect(!TutorPreloadRule.shouldPreload(s))
    }
}
