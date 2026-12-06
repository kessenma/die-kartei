//
//  PrepositionScene.swift
//  german-ai-flashcards
//
//  The scene lookup behind `PrepositionSceneView`: which words have a rendered scene (the
//  preposition, verb-pair and Kasus-lesson manifests) and how each one moves. Foundation only,
//  so the Android app reads the same manifests; the still lookup (`image(for:state:)`) and the
//  view stay per platform.
//

import Foundation

/// Naming and availability for the rendered preposition scenes.
enum PrepositionScene {
    /// A fixed-case relation's choreography, authored in the rig (`prep_render.py` `motion`
    /// keys) and published through the manifest with its vectors already remapped to Y-up.
    /// All vectors are deltas from the subject's resting position.
    nonisolated struct MotionSpec: Decodable {
        let kind: String
        let from: [Float]?
        let to: [Float]?
        let center: [Float]?
        let back: [Float]?
        let delta: [Float]?
        /// The reference's shove in a `cause` scene — wegen's block striking the ball.
        let push: [Float]?
        let arc: Float?
        /// Travel seconds for the shuttle leg; nil takes the default. seit's slow crawl is
        /// authored here, not hardcoded.
        let dur: Float?
        /// Substring naming which reference pieces move (`swap`); nil means all of them.
        let movers: String?
    }

    nonisolated struct Pose: Decodable {
        let asset: String
        let akkOffset: [Float]
        let motion: MotionSpec?
        /// The scene's motion is baked into the USDZ itself (the verb-pair scenes, from
        /// tools/blender/verben.py): it animates through its clips, with nothing for the runtime
        /// to choreograph. The clips still only play on the reveal.
        var baked: Bool? = nil

        /// Where the subject sits in the Akkusativ (moving) pose, relative to its resting pose.
        var offset: SIMD3<Float> {
            akkOffset.count == 3 ? SIMD3(akkOffset[0], akkOffset[1], akkOffset[2]) : .zero
        }

        /// Whether the live scene has anything to show that the still doesn't.
        ///
        /// Two-way relations move between their poses (`akkOffset`), and fixed-case ones now
        /// carry authored choreography (`motion`) — durch passes through, um orbits, aus pops
        /// out of the box. A relation with neither would render as a ball parked next to a
        /// prop, which the arrow-bearing still says better, so it falls back.
        var animates: Bool {
            PrepositionScene.drawsLive && (offset != .zero || motion != nil || baked == true)
        }
    }

    /// Nonisolated with its parts, because the static loader that decodes it runs off the main
    /// actor.
    private nonisolated struct Manifest: Decodable {
        let relations: [String: Pose]
    }

    /// The preposition scenes, plus the verb-pair scenes from their own manifest under
    /// `verb3d-<scene>` keys and the Kasus lessons' under `kasus3d-<scene>`. A file per rig
    /// (prep_render, verben, kasus_szenen); one lookup because every caller treats a scene as
    /// a scene.
    private static let manifest: Manifest = {
        func load(_ name: String) -> [String: Pose] {
            guard let url = AppResources.url(name, "json"),
                  let data = try? Data(contentsOf: url),
                  let decoded = try? JSONDecoder().decode(Manifest.self, from: data)
            else { return [:] }
            return decoded.relations
        }
        return Manifest(relations: load("prep3d-manifest")
            .merging(load("verb3d-manifest")) { prep, _ in prep }
            .merging(load("kasus3d-manifest")) { prep, _ in prep })
    }()

    static func pose(for word: String) -> Pose? { manifest.relations[word] }

    /// Whether this preposition has a scene at all — callers fall back to text rather than
    /// to a placeholder for the words that don't.
    static func exists(for word: String) -> Bool { manifest.relations[word] != nil }

    /// Whether this app draws the scenes live. Android has no 3D canvas yet (task 9.x), so it
    /// shows the stills everywhere, the path iOS takes under Reduce Motion.
    nonisolated static var drawsLive: Bool {
        #if os(Android)
        false
        #else
        true
        #endif
    }
}
