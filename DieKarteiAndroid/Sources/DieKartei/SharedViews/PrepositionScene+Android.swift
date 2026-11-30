// Android's stand-in for iOS's `PrepositionSceneView.swift` (RealityKit, Android-only file): the
// preposition and Kasus 3D scenes aren't on Android, so the shared screens that show one (the
// Kasus drill, the prepositions' rules sheet) find no scene and fall back to their text, as iOS
// does for a word without a scene. The stills come with task 5.7.

import SwiftUI

/// iOS's scene lookup: no scene exists here.
enum PrepositionScene {
    static func exists(for word: String) -> Bool { false }
    /// iOS's still of a scene (`kasus3d-*` / `prep3d-*` renders): none ship yet (task 5.7).
    static func image(for word: String, state: String, look: String = "dim") -> UIImage? { nil }

    /// iOS's pose of a scene (does it animate?): no scene, no pose.
    struct Pose {
        var animates: Bool { false }
    }

    static func pose(for word: String) -> Pose? { nil }
}

/// iOS's scene view, drawing nothing. The shared callers check `PrepositionScene.exists` first.
struct PrepositionSceneView: View {
    enum Mode: Equatable {
        case neutral
        case resolved(PrepositionCase)
    }

    let word: String
    var mode: Mode = .neutral
    var loops: Bool = false
    var restartToken: Int = 0

    var body: some View { EmptyView() }
}
