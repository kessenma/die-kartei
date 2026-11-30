// Android's half of iOS's `PrepositionSceneView.swift` (RealityKit, iOS-only). The scene lookup is
// shared (`PrepositionScene`, PrepositionScene.swift in the core, reading iOS's manifests); the
// stills are iOS's `*3d-*-dim.png` renders, copied into Module.xcassets/SceneStills by
// scripts/android_images.py and read as bitmaps (`SceneStills`). The view draws the still: the
// path iOS takes under Reduce Motion (`stillFallback`). Live 3D is task 9.x, so `PrepositionScene.drawsLive` is false here and no
// pose `animates` (the Kasus lesson's „Abspielen“ button stays hidden, as with Reduce Motion).

import SwiftUI

extension PrepositionScene {
    /// iOS's still lookup. Every scene ships a neutral and a dat still in the dim look; an akk
    /// still only where the scene has an Akkusativ pose (the two-way ones), so this answers nil
    /// for any other, as iOS's `UIImage(named:)` does.
    static func image(for word: String, state: String, look: String = "dim") -> UIImage? {
        guard look == "dim", let pose = pose(for: word) else { return nil }
        switch state {
        case "neutral", "dat": break
        case "akk": guard pose.offset != .zero else { return nil }
        default: return nil
        }
        return SceneStills.image(named: "\(pose.asset)-\(state)-\(look)")
    }
}

/// The stills as bitmaps, read from the asset catalog's files. Not `Image(name, bundle:)`: SkipUI
/// applies the modifiers of a named catalog image twice (its `RenderAssetImage` reuses the
/// caller's modifier), so the callers' `.scaleEffect(1.5)` drew at 2.25 and `.offset` doubled. A
/// `UIImage` takes SkipUI's bitmap path, which applies them once, as iOS draws them.
@MainActor
enum SceneStills {
    /// A few decoded stills (a 512-px still is 1 MB as a bitmap): enough for a screen's worth and
    /// the card on either side, without holding all 173.
    static let capacity = 8
    static var cache: [String: UIImage] = [:]
    static var recent: [String] = []

    static func image(named name: String) -> UIImage? {
        if let hit = cache[name] { return hit }
        guard let url = Bundle.module.url(forResource: name, withExtension: "png",
                                          subdirectory: "Module.xcassets/SceneStills/\(name).imageset"),
              let data = try? Data(contentsOf: url),
              let image = UIImage(data: data)
        else { return nil }
        cache[name] = image
        recent.append(name)
        if recent.count > capacity {
            cache[recent.removeFirst()] = nil
        }
        return image
    }
}

/// iOS's scene view, drawn as its still: the relation (neutral) on a question side, the
/// resolved still once answered, as iOS's `stillFallback`.
struct PrepositionSceneView: View {
    enum Mode: Equatable {
        case neutral
        case resolved(PrepositionCase)
    }

    let word: String
    var mode: Mode = .neutral
    var loops: Bool = false
    var restartToken: Int = 0

    var state: String {
        switch mode {
        case .neutral: "neutral"
        case .resolved: "dat"
        }
    }

    var body: some View {
        if let still = PrepositionScene.image(for: word, state: state) {
            Image(uiImage: still)
                .resizable()
                .scaledToFit()
        } else {
            Color.clear
        }
    }
}
