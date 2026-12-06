//
//  PlacementReviewView+Platform.swift
//  german-ai-flashcards
//
//  iOS's parts of the shared placement history (PlacementReviewView.swift): the write into the
//  coach's SwiftData memory, the share button (the export document is CoreTransferable) and the
//  preview. The Android app has its own file of this name.
//

import SwiftUI

extension PlacementReviewView {
    func sendToCoach(_ plan: PlacementCoachExport.Plan) -> String {
        PlacementCoachExport.send(plan, in: modelContext)
    }

    @ViewBuilder
    var exportShareButton: some View {
        if let exportDocument {
            ShareLink(
                item: exportDocument,
                preview: SharePreview("Placement results", image: Image(systemName: "doc.text"))
            ) {
                Image(systemName: "square.and.arrow.up")
            }
        }
    }
}

// MARK: - Preview

#Preview("Placement review · 4 themes") {
    TabView {
        ForEach(AppTheme.allCases) { theme in
            NavigationStack {
                PlacementReviewView(modelManager: MLXModelManager())
            }
            .environment(\.appTheme, theme)
        }
    }
    .tabViewStyle(.page)
}
