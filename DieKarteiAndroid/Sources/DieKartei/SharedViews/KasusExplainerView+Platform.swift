import SwiftUI

// Android's side of iOS's `KasusExplainerView+Platform.swift`: the Endungs-Werkstatt (3D) isn't on
// Android yet (task 5.5), so the explainers' library has no row for it.

extension KasusExplainerLibraryView {
    var werkstattRow: some View { EmptyView() }
}
