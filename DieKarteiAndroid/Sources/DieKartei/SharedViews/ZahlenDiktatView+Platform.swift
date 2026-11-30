// Android's side of the shared `ZahlenDiktatView` (iOS's file, linked): a finished round credits
// the day as iOS's `HoerenScoringService.save` does (the items, right or wrong, and the seconds).
// The round itself isn't kept yet: Android has no `HoerenRound` record (task 7.6).

import SwiftUI

extension ZahlenDiktatView {
    func saveRound() {
        StudyLog.shared.record(.hoeren(max(1, results.count)),
                               seconds: max(1, Int(Date().timeIntervalSince(startedAt))))
    }
}
