@testable import DieKarteiCore
import Observation
import SwiftUI

/// iOS's `ActivityRouter` (App/ActivityRouter.swift), for the iOS screens linked into SharedViews
/// that start a drill through it (`router.launch(.grammarDrill(…))`: the Endungs-Werkstatt's Bau
/// das Wort, Die Tabelle's Starten). The activities are Android's `GrammarLaunch`; ContentView puts
/// one router in the environment and presents what it holds over everything, as iOS's shell does.
@MainActor
@Observable
final class ActivityRouter {
    var active: GrammarLaunch?

    func launch(_ activity: GrammarLaunch) {
        active = activity
    }

    func dismiss() {
        active = nil
    }
}
