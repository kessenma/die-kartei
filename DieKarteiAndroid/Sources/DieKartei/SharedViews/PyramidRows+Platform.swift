// Android's parts of the shared pyramid rows (PyramidRows.swift; iOS has its own file of this
// name): where a layer row leads on Android, the Bauhaus icon's catalog image, and the link to
// the check history (iOS's PlacementReviewView, linked).

import SwiftUI
@testable import DieKarteiCore

/// A layer's activity on Android — the screens the Activity hub opens for the same skills.
struct PyramidLayerDestination: View {
    let id: PyramidLayerID

    var body: some View {
        switch id {
        case .fundament:                   PraepositionenHubView()
        case .wortschatzA1, .vertiefungA2: WortschatzHubView()
        case .geschichtenA1:               StoryListView()
        case .grammatikKern:               GrammatikView()
        case .spitze:                      ConversationPracticeView()
        }
    }
}

extension BauhausIcon {
    /// The rendered still, when the catalog has it (scripts/android_images.py copies iOS's). A
    /// named catalog image keeps its light and dark variants.
    static func assetImage(_ name: String) -> Image? {
        guard !name.isEmpty,
              Bundle.module.url(forResource: "light", withExtension: "png",
                                subdirectory: "Module.xcassets/AppImages/\(name).imageset") != nil
        else { return nil }
        return Image(name, bundle: .module)
    }
}

extension PyramidPlacementSection {
    /// Every check is kept; this list is where they're compared, switched and put away.
    var checkHistoryLink: some View {
        NavigationLink {
            PlacementReviewView(modelManager: host)
        } label: {
            Label(PyramidGuide.reviewLabel(checks: PlacementAttemptStore.attempts().count),
                  decorativeSystemImage: "list.bullet.rectangle")
                .font(.subheadline)
        }
    }
}
