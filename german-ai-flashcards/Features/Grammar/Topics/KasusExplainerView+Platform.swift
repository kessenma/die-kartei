import SwiftUI

// The explainers' library row that only iOS has: the Endungs-Werkstatt builds its words in 3D.
// The Android app's own `KasusExplainerView+Platform.swift` (DieKarteiAndroid/Sources/DieKartei/
// SharedViews) leaves the row out until the Werkstatt is there.

extension KasusExplainerLibraryView {
    var werkstattRow: some View {
        NavigationLink { EndungsWerkstattView() } label: {
            Label("Endungs-Werkstatt · Ending workshop", decorativeSystemImage: "cube.fill")
        }
    }
}
