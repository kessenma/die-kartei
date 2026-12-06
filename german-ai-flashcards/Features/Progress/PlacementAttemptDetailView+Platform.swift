//
//  PlacementAttemptDetailView+Platform.swift
//  german-ai-flashcards
//
//  The attempt screen's share button: the export document is iOS's (CoreTransferable). The Android
//  app has its own file of this name; the screen (`PlacementAttemptDetailView.swift`) is shared.
//

import SwiftUI

extension View {
    func placementExportToolbar(_ attempt: PlacementAttempt) -> some View {
        toolbar {
            if let exportDocument = PlacementExport.document(attempt: attempt) {
                ToolbarItem(placement: .primaryAction) {
                    ShareLink(
                        item: exportDocument,
                        preview: SharePreview("Placement check", image: Image(systemName: "doc.text"))
                    ) {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
        }
    }
}
