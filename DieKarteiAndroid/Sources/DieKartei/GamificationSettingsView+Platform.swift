@testable import DieKarteiCore
import SwiftUI

// Android's parts of Settings ▸ Gamification (iOS has its own file of this name): iOS's switches
// for celebrations, badges, the pyramid and „Weißt du es noch?“ (on Dein Weg). The placement
// check is under Your Level and on the Lernpyramide.

extension GamificationSettingsView {
    static let masterFooter = "The level card, daily goal (Tagesziel), badges (Abzeichen) and the learning pyramid (Lernpyramide) on Home. Off hides them all — your progress keeps accruing either way."

    var featureSwitches: some View {
        Section {
            Toggle("Celebrations", isOn: binding({ modelManager.gamificationCelebrationsEnabled },
                                                  { modelManager.gamificationCelebrationsEnabled = $0 }))
            Toggle("Badges (Abzeichen)", isOn: binding({ modelManager.gamificationBadgesEnabled },
                                                       { modelManager.gamificationBadgesEnabled = $0 }))
            Toggle("Learning pyramid", isOn: binding({ modelManager.gamificationPyramidEnabled },
                                                     { modelManager.gamificationPyramidEnabled = $0 }))
            Toggle("„Weißt du es noch?“", isOn: binding({ modelManager.gamificationRememberProbeEnabled },
                                                       { modelManager.gamificationRememberProbeEnabled = $0 }))
        } footer: {
            Text("Celebrations off keeps the numbers and badges, loses the confetti. „Weißt du es noch?“ is the one-question check on Dein Weg that re-tests something you mastered a while ago.")
        }
        .themedListRow()
    }

    var placementSection: some View { EmptyView() }
}
