//
//  PyramidView.swift
//  german-ai-flashcards
//
//  Die Lernpyramide — the learning path as a building. Six layers stack from the Fundament
//  (prepositions — every sentence stands on its case) to the Spitze (conversation), each filling
//  in from ghost to solid as the underlying mastery accrues (`PyramidService` does the math from
//  live stats; nothing is stored).
//
//  Three renderings of the same stack, one vocabulary:
//  - `PyramidView` — the full screen: one live RealityKit canvas (the app's one-live-scene rule)
//    over a tappable layer list that routes into each layer's activity.
//  - `PyramidGlyph` — a 2D trapezoid stack for rows and teasers (the "stills in lists" rule).
//    It, the layer rows, the summary and the Einstufung section are PyramidRows.swift (shared
//    with Android, which draws the glyph where iOS draws the scene).
//  - `PyramidSceneView` — the canvas. Procedural slabs for now, in the preposition scenes'
//    Bauhaus vocabulary (charcoal, flat shading, same camera/light rig). When Blender renders
//    land (`tools/blender/pyramid_render.py`, see docs/GAMIFICATION.md), they swap in here —
//    one asset per layer state, same naming discipline as the prep scenes.
//

import SwiftUI
import SwiftData
import RealityKit

// MARK: - Full screen

struct PyramidView: View {
    @Bindable var coordinator: GenerationCoordinator

    @Environment(\.appTheme) private var theme

    @Query private var prepositionStats: [PrepositionStat]
    @Query private var cards: [SavedCard]
    @Query private var storyAttempts: [StoryQuizAttempt]
    @Query private var profiles: [LearnerProfile]
    @Query private var studyDays: [StudyDay]
    @Query private var articleStats: [ArticleWordStat]
    @Query private var matchingStats: [MatchingPairStat]

    @Query private var conversations: [ChatConversation]

    @State private var showPlacement = false
    /// The placement estimate lives in UserDefaults, which SwiftUI can't observe. Bumping this
    /// after a retake or a clear is what re-reads it into the layers above.
    @State private var placementRevision = 0
    /// The slab the learner tapped in the canvas; drives the scene's focus and the chip overlay.
    @State private var focusedLayer: PyramidLayerID?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var layers: [PyramidLayerState] {
        PyramidService.layers(from: PyramidService.snapshot(
            prepositionStats: prepositionStats,
            cards: cards,
            storyAttempts: storyAttempts,
            profile: profiles.first,
            studyDays: studyDays,
            articleStats: articleStats,
            matchingStats: matchingStats,
            placement: placement,
            conversations: conversations
        ))
    }

    /// Re-read whenever `placementRevision` changes — the estimate lives in UserDefaults, which
    /// SwiftUI can't observe on its own.
    private var placement: PlacementResult? {
        _ = placementRevision
        return PlacementService.current
    }

    var body: some View {
        List {
            Section {
                PyramidSceneView(layers: layers, focused: $focusedLayer)
                    .frame(height: 260)
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                    .overlay(alignment: .bottom) {
                        if let focusedLayer, let state = layers.first(where: { $0.id == focusedLayer }) {
                            focusChip(state)
                                .padding(.horizontal, 12)
                                .padding(.bottom, 8)
                                .transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                    }
                    .animation(reduceMotion ? nil : .spring(duration: 0.35), value: focusedLayer)

                // One number, and it only ever means proven (PyramidRows.swift).
                PyramidSummaryRow(layers: layers)
            } header: {
                Text(PyramidSummaryRow.header).themedSectionHeader()
            } footer: {
                Text(PyramidSummaryRow.footer)
                    .font(.caption2)
            }
            .themedListRow()

            PyramidCoachSection(
                modelManager: coordinator.modelManager,
                mlxService: coordinator.mlxService,
                placement: placement
            )

            PyramidLayersSection(layers: layers, counts: guideCounts) { id in
                PyramidLayerDestination(coordinator: coordinator, id: id)
            }

            PyramidPlacementSection(placement: placement, layers: layers, host: coordinator.modelManager) {
                showPlacement = true
            }
        }
        .navigationTitle("Lernpyramide")
        .navigationBarTitleDisplayMode(.inline)
        .themedListScreen()
        .onAppear { celebrateCompletedLayers() }
        .sheet(isPresented: $showPlacement) {
            PlacementQuizView(modelManager: coordinator.modelManager) { _ in
                placementRevision += 1
            }
        }
    }

    /// What the layer rows count (PyramidGuide.swift words them).
    private var guideCounts: PyramidGuide.Counts {
        let now = Date()
        return PyramidGuide.Counts(
            trickyPrepositions: prepositionStats.filter(\.isTricky).count,
            trickyNouns: articleStats.filter(\.isTricky).count,
            trickyPairs: matchingStats.filter(\.isTricky).count,
            dueCards: cards.filter { ($0.nextReviewDate ?? .distantFuture) <= now }.count,
            grammar: profiles.first?.grammar ?? [:]
        )
    }

    // MARK: - Focus chip

    /// The floating card the canvas shows for a tapped slab: what the layer is, where it stands,
    /// and a way in — the scene answering questions in place without stealing the list's job.
    private func focusChip(_ layer: PyramidLayerState) -> some View {
        HStack(spacing: 10) {
            BauhausIcon(assetName: "pyramid-icon-\(layer.id.rawValue)",
                        fallbackSystemImage: layer.id.systemImage,
                        fallbackTint: .white,
                        fallbackBackground: layer.id.tint,
                        size: 40)
            VStack(alignment: .leading, spacing: 1) {
                Text(layer.id.germanTitle)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(layer.detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            NavigationLink { PyramidLayerDestination(coordinator: coordinator, id: layer.id) } label: {
                Text("Öffnen")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(layer.id.tint, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open \(layer.id.germanTitle)")
            Button { focusedLayer = nil } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(.regularMaterial,
                    in: RoundedRectangle(cornerRadius: theme.innerRadius(12), style: .continuous))
    }

    /// Fires the layer-complete celebration for any layer that finished since the last visit.
    private func celebrateCompletedLayers() {
        let manager = coordinator.modelManager
        for layer in layers where layer.isComplete {
            CelebrationCenter.shared.presentLayerComplete(layer.id, manager: manager)
        }
    }
}

// MARK: - 3D scene

/// One live canvas, procedural slabs, the preposition rig's camera and lights. Render states
/// follow the same ghost → building → solid language as the glyph; the active layer (the lowest
/// unfinished one) breathes gently so the eye lands on where to build next. Tapping a slab
/// focuses it: the turntable pauses, the camera eases in, the rest of the stack dims, and the
/// parent overlays a chip naming the layer.
struct PyramidSceneView: View {
    let layers: [PyramidLayerState]
    @Binding var focused: PyramidLayerID?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = true
    @State private var startedAt = Date()

    var body: some View {
        Group {
            if reduceMotion {
                // No timeline: the scene re-renders only on state changes, so focus snaps.
                PyramidRealityScene(layers: layers, clock: 0, reduceMotion: true, focused: $focused)
            } else {
                TimelineView(.animation(paused: !isVisible)) { timeline in
                    let t = Float(timeline.date.timeIntervalSince(startedAt))
                    PyramidRealityScene(layers: layers, clock: t, reduceMotion: false, focused: $focused)
                }
            }
        }
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
        // Scrolled offscreen counts as gone: the timeline clock drives everything here
        // (turntable, breathing, camera easing), so freezing it stops the per-frame work.
        .onScrollVisibilityChange(threshold: 0.05) { isVisible = $0 }
    }
}

/// The RealityKit half. Geometry is built once; the `update` pass re-tints, re-ghosts and
/// re-poses per frame, so a layer that completes mid-visit visibly settles into place.
///
/// Focus is pure bookkeeping over the free-running clock: on every toggle the current turntable
/// angle and camera pose are recorded as the new "from", so the freeze, the resume and the dolly
/// are all continuous — no @State is ever mutated inside the update pass.
private struct PyramidRealityScene: View {
    let layers: [PyramidLayerState]
    /// Free-running clock (seconds since the canvas appeared); 0 under Reduce Motion.
    let clock: Float
    let reduceMotion: Bool
    @Binding var focused: PyramidLayerID?

    @State private var root = Entity()
    @State private var slabs: [(id: PyramidLayerID, entity: ModelEntity)] = []
    @State private var cap: ModelEntity?
    @State private var camera = PerspectiveCamera()

    // Focus-transition bookkeeping, recorded in the tap handler (never in `update`).
    @State private var baseAngle: Float = 0.6
    @State private var baseClock: Float = 0
    @State private var camFromPosition: SIMD3<Float> = Self.homePosition
    @State private var camFromLook: SIMD3<Float> = Self.homeLook
    /// Clock at the last focus toggle; negative means "settled, no transition running".
    @State private var transitionStart: Float = -1

    private static let homePosition: SIMD3<Float> = [3.4, 2.9, 9.2]
    private static let homeLook: SIMD3<Float> = [0, 0.1, 0]
    private static let turntableSpeed: Float = 0.45
    private static let transitionSeconds: Float = 0.55

    // The stack's proportions — shared by geometry and the focus camera.
    private static let slabHeight: Float = 0.30
    private static let slabGap: Float = 0.05
    private static var stackHeight: Float {
        let count = Float(PyramidLayerID.allCases.count)
        return count * slabHeight + (count - 1) * slabGap
    }

    /// The lowest unfinished layer — where the build continues.
    private var activeLayer: PyramidLayerID? {
        layers.first(where: { !$0.isComplete })?.id
    }

    private var allComplete: Bool { layers.allSatisfy(\.isComplete) }

    var body: some View {
        RealityView { content in
            // The same raked three-quarter framing and key/rim/fill rig as the preposition
            // scenes, so the pyramid reads as the same world, not a new one.
            camera.camera.fieldOfViewInDegrees = 30
            camera.position = Self.homePosition
            camera.look(at: Self.homeLook, from: camera.position, relativeTo: nil)
            content.add(camera)

            let key = DirectionalLight()
            key.light.intensity = 5200
            key.shadow = DirectionalLightComponent.Shadow(maximumDistance: 24, depthBias: 1.2)
            key.look(at: .zero, from: [-4.6, 6.4, 4.2], relativeTo: nil)
            content.add(key)

            let rim = DirectionalLight()
            rim.light.intensity = 3000
            rim.look(at: .zero, from: [4.8, 2.6, -4.4], relativeTo: nil)
            content.add(rim)

            let fill = DirectionalLight()
            fill.light.intensity = 900
            fill.look(at: .zero, from: [4.2, 0.6, 6.4], relativeTo: nil)
            content.add(fill)

            // Geometry is added by the task below, not here — the same one-canvas rule as the
            // preposition scenes: `make` runs once, so content arrives from a task and the
            // update pass re-poses it.
            content.add(root)
        } update: { _ in
            root.transform.rotation = simd_quatf(angle: currentAngle(at: clock), axis: [0, 1, 0])

            let position = interpolatedCameraPosition(at: clock)
            camera.look(at: interpolatedCameraLook(at: clock), from: position, relativeTo: nil)

            for slab in slabs {
                let state = layers.first { $0.id == slab.id }
                let total = state?.fill ?? 0
                let earned = state?.earnedFill ?? 0
                let ghosted = total <= 0

                // Two dimensions, two channels: how *solid* a slab stands comes from everything
                // credited, while how much *color* it carries comes only from what's been proven.
                // An estimated layer is therefore visibly there but drained of its tint — present,
                // not earned — which is the whole distinction the pyramid is trying to draw.
                var opacity: Float = ghosted ? 0.13 : (earned >= 1 ? 1 : Float(0.28 + 0.5 * total))
                if let focused {
                    // Focus never hides information — it re-weights it. The chosen slab is lifted
                    // to readable no matter how ghostly, everything else steps back.
                    opacity = slab.id == focused ? max(opacity, 0.55) : opacity * 0.35
                }
                slab.entity.components.set(OpacityComponent(opacity: opacity))

                let earnedShare = total > 0 ? earned / total : 0
                let color = ghosted
                    ? Color(white: 0.42)
                    : slab.id.tint.mix(with: Color(white: 0.45), by: 1 - earnedShare)
                tint(slab.entity, color)

                // The active layer breathes (unless a focus holds the stage); the focused slab
                // stands slightly proud, everything else stands still.
                let scale: Float
                if slab.id == focused {
                    scale = 1.035
                } else if slab.id == activeLayer && !allComplete && focused == nil {
                    scale = 1 + 0.025 * (0.5 + 0.5 * sin(clock * 2.2))
                } else {
                    scale = 1
                }
                slab.entity.scale = SIMD3(repeating: scale)
            }
            cap?.isEnabled = allComplete
            if let cap { tint(cap, Color(white: 0.22)) }
        }
        .gesture(
            SpatialTapGesture().targetedToAnyEntity().onEnded { value in
                guard let tapped = slabID(for: value.entity) else { return }
                // Record the continuity state *before* toggling, so angle and camera pick up
                // exactly where this frame leaves them.
                baseAngle = currentAngle(at: clock)
                baseClock = clock
                camFromPosition = interpolatedCameraPosition(at: clock)
                camFromLook = interpolatedCameraLook(at: clock)
                transitionStart = reduceMotion ? -1 : clock
                focused = (focused == tapped) ? nil : tapped
            }
        )
        .task { buildStack() }
    }

    // MARK: Focus math

    private func slabID(for entity: Entity) -> PyramidLayerID? {
        var current: Entity? = entity
        while let cursor = current {
            if let match = slabs.first(where: { $0.entity == cursor }) { return match.id }
            current = cursor.parent
        }
        return nil
    }

    /// Turntable angle: frozen while focused, resuming seamlessly from the frozen angle after.
    private func currentAngle(at t: Float) -> Float {
        focused != nil ? baseAngle : baseAngle + (t - baseClock) * Self.turntableSpeed
    }

    /// 0…1 smoothstep progress of the camera transition; snapped under Reduce Motion.
    private func transitionProgress(at t: Float) -> Float {
        guard !reduceMotion, transitionStart >= 0 else { return 1 }
        let linear = min(1, max(0, (t - transitionStart) / Self.transitionSeconds))
        return linear * linear * (3 - 2 * linear)
    }

    private func slabCenterY(_ id: PyramidLayerID) -> Float {
        -Self.stackHeight / 2 + Self.slabHeight / 2
            + Float(id.indexFromBottom) * (Self.slabHeight + Self.slabGap)
    }

    private func targetCameraPosition() -> SIMD3<Float> {
        guard let focused else { return Self.homePosition }
        // Dolly in and settle level with the slab; higher (narrower) slabs get a touch closer.
        let y = slabCenterY(focused)
        let closeness = 1 - 0.06 * Float(focused.indexFromBottom)
        return [2.4 * closeness, y + 1.0, 6.2 * closeness]
    }

    private func targetCameraLook() -> SIMD3<Float> {
        guard let focused else { return Self.homeLook }
        return [0, slabCenterY(focused), 0]
    }

    private func interpolatedCameraPosition(at t: Float) -> SIMD3<Float> {
        simd_mix(camFromPosition, targetCameraPosition(), SIMD3(repeating: transitionProgress(at: t)))
    }

    private func interpolatedCameraLook(at t: Float) -> SIMD3<Float> {
        simd_mix(camFromLook, targetCameraLook(), SIMD3(repeating: transitionProgress(at: t)))
    }

    // MARK: Geometry

    /// Builds the six slabs once, bottom layer first. When the Blender renders land they replace
    /// this geometry under the same canvas — the camera, lights and update pass stay.
    private func buildStack() {
        root.children.removeAll()
        slabs = []

        let ordered = PyramidLayerID.allCases   // fundament … spitze, bottom → top
        let slabHeight = Self.slabHeight
        let gap = Self.slabGap
        let total = Self.stackHeight

        for (index, layer) in ordered.enumerated() {
            let width: Float = 2.5 - Float(index) * 0.36
            let slab = ModelEntity(
                mesh: .generateBox(size: [width, slabHeight, width]),
                materials: [pyramidMaterial(Color(white: 0.42))]
            )
            let y = -total / 2 + slabHeight / 2 + Float(index) * (slabHeight + gap)
            slab.position = [0, y, 0]
            // Tappable: focus is how the canvas answers "what is this layer?" in place.
            slab.components.set(CollisionComponent(shapes: [.generateBox(size: [width, slabHeight, width])]))
            slab.components.set(InputTargetComponent())
            root.addChild(slab)
            slabs.append((layer, slab))
        }

        // The capstone: the preposition scenes' ball, set on the peak once every layer stands.
        let ball = ModelEntity(
            mesh: .generateSphere(radius: 0.17),
            materials: [pyramidMaterial(Color(white: 0.22))]
        )
        ball.position = [0, total / 2 + 0.2, 0]
        ball.isEnabled = false
        root.addChild(ball)
        cap = ball
    }

    private func pyramidMaterial(_ color: Color) -> PhysicallyBasedMaterial {
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: UIColor(color))
        material.roughness = 0.65
        return material
    }

    private func tint(_ entity: ModelEntity, _ color: Color) {
        guard var material = entity.model?.materials.first as? PhysicallyBasedMaterial else { return }
        material.baseColor = .init(tint: UIColor(color))
        entity.model?.materials[0] = material
    }
}
