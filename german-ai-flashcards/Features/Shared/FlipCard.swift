//
//  FlipCard.swift
//  german-ai-flashcards
//
//  A card that turns over like a real index card, the same on iOS and Android.
//
//  Two faces in a ZStack, each carrying its own card background and exactly **one**
//  `rotation3DEffect`. No counter-rotation and no nested 3D layers: on Android every
//  `rotation3DEffect` is its own Compose `graphicsLayer` with its own camera, so a counter-rotated
//  face drifts out of step with the card (docs/ui-polish/ANIMATION_INVENTORY.md §4.1).
//
//  iOS: the front turns 0° → 180° and the back −180° → 0° with the caller's
//  `withAnimation(FlipMotion.animation)`; each face's opacity switches at d/2 through a delayed,
//  near-instant `.animation(_:value:)`, so the back appears when the card is edge-on.
//
//  Android turns the card in two halves of its own: the face that's up eases in to edge-on, then
//  (after a `Task.sleep` of half the flip) the faces switch and the other face eases out flat. A
//  late timer only holds the card edge-on a moment longer; it can't show a face past 90°,
//  mirrored. iOS's delayed switch showed the back mirrored from the first frame inside the
//  Präpositionen pager on Android, and a plain timed switch let one slow frame show the face past
//  90° (recordings: UI_POLISH.md Phase M1). The two-half turn on iOS cross-faded the faces and
//  switched early under the RealityKit scene's load, so iOS keeps the single turn.
//
//  Callers flip the Bool inside `withAnimation(FlipMotion.animation)`. A reset that shouldn't
//  turn (paging to the next card) re-keys the card with `.id`, as `PrepositionCardsView.flipEpoch`
//  does (iOS also snaps unanimated changes by itself).
//

import SwiftUI

/// Timing for every card flip.
enum FlipMotion {
    /// Seconds for a full turn.
    static let duration: Double = 0.45
    static var animation: Animation { .easeInOut(duration: duration) }
}

/// Two faces of one card. Each face draws its own background; the hidden face is invisible, takes
/// no taps and is hidden from VoiceOver/TalkBack. (iOS leaves a view at opacity 0 out of VoiceOver
/// by itself; an `accessibilityHidden(false)` there would re-expose the face's own hidden
/// decorations, so only Android gets the modifier.)
struct FlipCard<Front: View, Back: View>: View {
    /// iOS watches the flip through the binding, so the card turns even when the parent's body
    /// doesn't re-run.
    @Binding var isFlipped: Bool
    /// The same value, read once by the parent when it builds the card; Android watches this.
    /// In Fuse a read of the binding here would tie the faces' opacities to the caller's ease.
    let showsBack: Bool
    /// Seconds for the whole turn.
    var duration: Double
    var front: () -> Front
    var back: () -> Back

    /// Callers' face closures shouldn't read animated state (compute it before building the card):
    /// in Fuse such a read would attach to the face's opacity.
    init(isFlipped: Binding<Bool>, duration: Double = FlipMotion.duration,
         @ViewBuilder front: @escaping () -> Front, @ViewBuilder back: @escaping () -> Back) {
        _isFlipped = isFlipped
        showsBack = isFlipped.wrappedValue
        self.duration = duration
        self.front = front
        self.back = back
    }

    /// The face on screen (nil until the card has appeared).
    @State var faceShowsBack: Bool? = nil
    /// The up face's angle: 0 flat, ±90 edge-on. The hidden face rests edge-on (front +90, back −90).
    @State var upAngle: Double = 0
    /// Bumped per turn, so a late half from an earlier tap doesn't finish over a newer one.
    @State var turn = 0

    /// The flip as asked for (see `isFlipped`, `showsBack`).
    var flippedNow: Bool {
        #if os(Android)
        return showsBack
        #else
        return isFlipped
        #endif
    }

    var backIsUp: Bool {
        #if os(Android)
        return faceShowsBack ?? flippedNow
        #else
        return isFlipped
        #endif
    }

    /// iOS: the faces switch when the card is edge-on. A 1 ms tween rather than a zero-length
    /// one, so it can't be treated as "no animation" with the delay dropped.
    var faceSwitch: Animation { .linear(duration: 0.001).delay(duration / 2) }
    var frontDegrees: Double { backIsUp ? 90 : upAngle }
    var backDegrees: Double { backIsUp ? upAngle : -90 }

    var body: some View {
        ZStack {
            front()
                // A no-op, but an animatable one: in Fuse it takes any animated read still pending
                // from the parent's body (a padding or `.id` doesn't), which would otherwise attach
                // to the opacity below and fade the faces instead of switching them.
                .offset(x: 0, y: 0)
                .opacity(backIsUp ? 0 : 1)
                #if !os(Android)
                .animation(faceSwitch, value: isFlipped)
                #endif
                .allowsHitTesting(!flippedNow)
                #if os(Android)
                .accessibilityHidden(flippedNow)
                .rotation3DEffect(.degrees(frontDegrees), axis: (x: 0, y: 1, z: 0))
                #else
                .rotation3DEffect(.degrees(isFlipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
                #endif
            back()
                .offset(x: 0, y: 0)
                .opacity(backIsUp ? 1 : 0)
                #if !os(Android)
                .animation(faceSwitch, value: isFlipped)
                #endif
                .allowsHitTesting(flippedNow)
                #if os(Android)
                .accessibilityHidden(!flippedNow)
                .rotation3DEffect(.degrees(backDegrees), axis: (x: 0, y: 1, z: 0))
                #else
                .rotation3DEffect(.degrees(isFlipped ? 0 : -180), axis: (x: 0, y: 1, z: 0))
                #endif
        }
        #if os(Android)
        .onAppear { faceShowsBack = flippedNow }
        .onChange(of: flippedNow) { old, new in
            if faceShowsBack == nil { faceShowsBack = old }
            turn += 1
            let thisTurn = turn
            let half = duration / 2
            // First half: the face that's up turns away to edge-on, towards its resting side.
            withAnimation(.easeIn(duration: half)) { upAngle = old ? -90 : 90 }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(half * 1_000_000_000))
                guard thisTurn == turn else { return }
                // Second half: switch faces while edge-on, then the new face turns in flat, a
                // frame later so the switch can't ride the turn's ease.
                faceShowsBack = new
                upAngle = new ? -90 : 90
                try? await Task.sleep(nanoseconds: 16_000_000)
                guard thisTurn == turn else { return }
                withAnimation(.easeOut(duration: half)) { upAngle = 0 }
            }
        }
        #else
        // An unanimated reset snaps both faces at once instead of holding a mirrored back for
        // half a flip.
        .transaction { transaction in
            if transaction.animation == nil { transaction.disablesAnimations = true }
        }
        #endif
    }
}

#if !os(Android)
#Preview("FlipCard") {
    @Previewable @State var flipped = false
    FlipCard(isFlipped: $flipped) {
        RoundedRectangle(cornerRadius: 16).fill(.yellow.opacity(0.3))
            .overlay(Text("Vorderseite").font(.title))
    } back: {
        RoundedRectangle(cornerRadius: 16).fill(.blue.opacity(0.3))
            .overlay(Text("Rückseite").font(.title))
    }
    .frame(height: 280)
    .padding()
    .onTapGesture { withAnimation(FlipMotion.animation) { flipped.toggle() } }
}
#endif
