//
//  SchreibblattJubelScene.swift
//  german-ai-flashcards
//
//  The finish screen's scene (`SchreibblattCelebration`): die Figur cheering beside a gold trophy.
//  RealityKit, so it is a file of its own; Android has a stand-in with the same name.
//

import RealityKit
import SwiftUI

// MARK: - The scene

/// Die Figur cheering beside the trophy: the „sich freuen über" scene, trophy in gold.
struct SchreibblattJubelScene: View {
    static let asset = "verb3d-freuen_ueber"
    static let gold = Color(light: 0xD9A21B, dark: 0xF0C24B)
    /// Three cheers, then the clip holds its first pose (arms up).
    static let cheers = 3

    /// Bump to cheer again without rebuilding the RealityKit surface (see `FigurSceneView`).
    var restartToken: Int = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var root = Entity()
    @State private var camera = PerspectiveCamera()
    @State private var loaded: Entity?
    @State private var isAnimating = false
    @State private var stopper: Task<Void, Never>?

    var body: some View {
        if LightweightGraphics.isActive || reduceMotion {
            still
        } else {
            TimelineView(.animation(paused: !isAnimating)) { context in
                canvas(beat: context.date)
            }
            .task { await load() }
            .onChange(of: restartToken) { cheer() }
            .onDisappear { stopper?.cancel(); isAnimating = false }
        }
    }

    /// The scene's own still, on a light disc so the charcoal figure reads on a dark ground too.
    private var still: some View {
        ZStack {
            Circle()
                .fill(Color(white: 0.96))
                .frame(width: 260, height: 260)
            if let image = UIImage(named: "\(Self.asset)-neutral-dim") {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 300, height: 300)
            }
        }
    }

    private func canvas(beat: Date) -> some View {
        RealityView { content in
            camera.camera.fieldOfViewInDegrees = 30
            content.add(camera)
            for light in SceneRig.lights() { content.add(light) }
            content.add(root)
        } update: { _ in
            // Reading the beat makes each tick a change, so the frame is presented (FigurSceneView).
            _ = beat
        }
    }

    private func load() async {
        guard loaded == nil,
              let scene = try? await Entity(named: Self.asset, in: .main) else { return }
        scene.removeCamerasAndLights()
        scene.tintEveryModel(FigurScene.defaultTint)
        Self.subject(in: scene)?.tintEveryModel(Self.gold)
        // Framed on the bind pose: the figure and the trophy, centred, the jump's headroom kept.
        let bounds = scene.visualBounds(relativeTo: nil)
        let target = bounds.center + SIMD3<Float>(0, 0.08, 0)
        SceneRig.aim(camera, at: target, distance: 5.4)
        loaded = scene
        root.addChild(scene)
        cheer()
    }

    /// The trophy: the scene's `subject` prim (the name the verb rig gives the tinted object).
    private static func subject(in scene: Entity) -> Entity? {
        var queue = Array(scene.children)
        while !queue.isEmpty {
            let next = queue.removeFirst()
            if next.name.lowercased().contains("subject") { return next }
            queue.append(contentsOf: next.children)
        }
        return nil
    }

    private func cheer() {
        guard let scene = loaded else { return }
        let clips = scene.availableAnimations
        guard let clip = clips.first(where: { $0.name == "global scene animation" })
                ?? clips.max(by: { $0.definition.duration < $1.definition.duration })
        else { return }
        scene.stopAllAnimations(recursive: true)
        scene.playAnimation(clip.repeat(count: Self.cheers))
        stopper?.cancel()
        isAnimating = true
        let length = clip.definition.duration * Double(Self.cheers)
        stopper = Task { @MainActor in
            try? await Task.sleep(for: .seconds(length + 0.4))
            guard !Task.isCancelled else { return }
            isAnimating = false
        }
    }
}
