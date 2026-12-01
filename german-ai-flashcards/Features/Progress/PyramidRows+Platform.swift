//
//  PyramidRows+Platform.swift
//  german-ai-flashcards
//
//  iOS's parts of the shared pyramid rows (PyramidRows.swift): where a layer row leads, the
//  Bauhaus icon's catalog image, and the link to the check history. The Android app has its own
//  file of this name.
//

import SwiftUI

/// A layer's activity — the same destinations the Activity hub uses.
struct PyramidLayerDestination: View {
    @Bindable var coordinator: GenerationCoordinator
    let id: PyramidLayerID

    var body: some View {
        switch id {
        case .fundament:
            PrepositionHubView(modelManager: coordinator.modelManager)
        case .wortschatzA1:
            WortschatzHubView(coordinator: coordinator, initialLevels: [.a1])
        case .geschichtenA1:
            StoryListView(modelManager: coordinator.modelManager, mlxService: coordinator.mlxService)
        case .grammatikKern:
            GrammarHubView(modelManager: coordinator.modelManager, mlxService: coordinator.mlxService)
        case .vertiefungA2:
            WortschatzHubView(coordinator: coordinator, initialLevels: [.a2])
        case .spitze:
            ConversationListView(modelManager: coordinator.modelManager, mlxService: coordinator.mlxService)
        }
    }
}

extension BauhausIcon {
    /// The rendered still, when the catalog has it.
    static func assetImage(_ name: String) -> Image? {
        UIImage(named: name) != nil ? Image(name) : nil
    }
}

extension PyramidPlacementSection {
    /// Every check is kept; this list is where they're compared, switched and put away.
    var checkHistoryLink: some View {
        NavigationLink {
            PlacementReviewView(modelManager: host)
        } label: {
            Label(PyramidGuide.reviewLabel(checks: PlacementAttemptStore.attempts().count),
                  systemImage: "list.bullet.rectangle")
                .font(.subheadline)
        }
    }
}
