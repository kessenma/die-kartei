@testable import DieKarteiCore
import SwiftUI

/// iOS's `CelebrationOverlayHost` on Android: shows whatever `CelebrationCenter` holds (a goal met,
/// a level up, a streak milestone, a new badge) with iOS's card (CelebrationOverlay.swift). One
/// instance over the tab bar. No rating prompt after it, unlike iOS.
struct CelebrationOverlayHost: View {
    @State var center = CelebrationCenter.shared

    var body: some View {
        ZStack {
            if let celebration = center.current {
                CelebrationOverlay(celebration: celebration) { center.dismiss() }
                    .transition(.opacity)
            }
        }
        .allowsHitTesting(center.current != nil)
    }
}
