// The attempt screen's share button is iOS's (its export document uses CoreTransferable): none on
// Android yet. The screen (PlacementAttemptDetailView.swift) is iOS's file.

import SwiftUI
@testable import DieKarteiCore

extension View {
    func placementExportToolbar(_ attempt: PlacementAttempt) -> some View { self }
}
