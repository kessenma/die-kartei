@testable import DieKarteiCore
import SwiftUI

// Android's parts of Settings ▸ Gamification (iOS has its own file of this name): iOS's switches
// for celebrations and badges. The pyramid and „Weißt du es noch?“ aren't on Android yet, and the
// placement check is under Your Level.

extension GamificationSettingsView {
    static let masterFooter = "The level card, daily goal (Tagesziel) and badges (Abzeichen) on Home. Off hides them all — your progress keeps accruing either way."

    var featureSwitches: some View {
        Section {
            Toggle("Celebrations", isOn: binding({ modelManager.gamificationCelebrationsEnabled },
                                                  { modelManager.gamificationCelebrationsEnabled = $0 }))
            Toggle("Badges (Abzeichen)", isOn: binding({ modelManager.gamificationBadgesEnabled },
                                                       { modelManager.gamificationBadgesEnabled = $0 }))
        } footer: {
            Text("Celebrations off keeps the numbers and badges, loses the confetti.")
        }
        .themedListRow()
    }

    var placementSection: some View { EmptyView() }
}
