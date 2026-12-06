// Android's parts of the shared placement history (PlacementReviewView.swift is iOS's file; iOS
// has its own file of this name): the hand-off writes into Android's coach memory, and there's
// no share button (iOS's export document is CoreTransferable), so the export is a stand-in that
// makes nothing.

import SwiftUI
@testable import DieKarteiCore

extension PlacementReviewView {
    func sendToCoach(_ plan: PlacementCoachExport.Plan) -> String {
        guard !plan.isEmpty else { return "" }
        CoachMemory.shared.noteVocabEncounters(plan.words, source: MemorySource.placement)
        CoachMemory.shared.noteSlips(plan.slips)
        return PlacementCoachExport.didSend(plan)
    }

    var exportShareButton: some View { EmptyView() }
}

/// iOS's export file (CoreTransferable): none on Android yet.
struct PlacementExportDocument {}

enum PlacementExport {
    static func document(attempts: [PlacementAttempt], visible: [PlacementReviewItem],
                         filter: PlacementReviewFilter) -> PlacementExportDocument? { nil }
}
