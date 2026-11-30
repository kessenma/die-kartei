@testable import DieKarteiCore
import SwiftUI

// Android's parts of Settings ▸ Gamification (iOS has its own file of this name). Only the master
// switch and the daily goal: celebrations, badges, the pyramid and „Weißt du es noch?“ aren't on
// Android yet (task 6.2), and the placement check is under Your Level.

extension GamificationSettingsView {
    static let masterFooter = "The level card and the daily goal (Tagesziel) on Home. Off hides them — your progress keeps accruing either way."

    var featureSwitches: some View { EmptyView() }

    var placementSection: some View { EmptyView() }
}
