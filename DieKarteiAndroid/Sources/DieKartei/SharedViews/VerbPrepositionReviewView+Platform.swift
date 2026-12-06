// Android's half of iOS's Wiederholen screen (`VerbPrepositionReviewView`, linked): its review
// box is the record store's (`VerbReviewStore`). iOS's file of the same name hands it the
// SwiftData deck. Android-only.

@testable import DieKarteiCore
import SwiftUI

extension VerbPrepositionReviewView {
    func makeBox() -> any VerbReviewBox { VerbReviewStore.shared }
}
