//
//  FlipCard.swift
//  german-ai-flashcards
//
//  A card that turns over like a real index card, the same on iOS and Android.
//
//  Two faces in a ZStack, each carrying its own card background and exactly **one**
//  `rotation3DEffect`: the front turns 0° → 180°, the back −180° → 0°. Each face's opacity switches
//  at the halfway point (the card edge-on) through a delayed, near-instant animation, so the back
//  appears only once the front has turned away. No counter-rotation and no nested 3D layers: on
//  Android every `rotation3DEffect` is its own Compose `graphicsLayer` with its own camera, so a
//  counter-rotated face drifts out of step with the card (docs/ui-polish/ANIMATION_INVENTORY.md §4.1).
//
//  Drive it with `withAnimation(FlipMotion.animation) { flipped.toggle() }`. Keep the easing
//  symmetric (ease-in-out): the 90° moment is then at d/2 on both platforms. A spring would put it
//  somewhere else, and SkipUI's springs wind up the wrong way first.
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
    /// Read by the rotations themselves. Skip Fuse animates a modifier only when its own
    /// arguments read the state that `withAnimation` wrote; a plain Bool handed down from the
    /// parent made Android snap without turning.
    @Binding var isFlipped: Bool
    /// The same value, read once by the parent when it builds the card, for the face switch. The
    /// opacities must *not* read the binding: in Fuse that ties them to the flip's own ease and
    /// the faces cross-fade instead of switching at 90°.
    let showsBack: Bool
    /// Must match the `withAnimation` duration that drives the flip, or the faces switch off-edge.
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

    #if os(Android)
    // Android turns the card in two halves of its own: the face that's up turns to edge-on
    // (ease-in), then, after a `Task.sleep` of half the flip, the faces switch and the other one
    // turns in from edge-on (ease-out). SkipUI's delayed `.animation(_:value:)` switch (iOS's way,
    // below) held in the deck player but not inside the Präpositionen pager, where the back showed
    // mirrored from the first frame; a plain timed switch let a slow frame show the face past 90°,
    // mirrored. Split this way, a late timer only holds the card edge-on a moment longer.
    /// The face on screen (nil until the card has appeared).
    @State var faceShowsBack: Bool? = nil
    /// The up face's angle: 0 flat, ±90 edge-on. The hidden face rests edge-on (front +90, back −90).
    @State var upAngle: Double = 0
    /// Bumped per turn, so a late half from an earlier tap doesn't finish over a newer one.
    @State var turn = 0
    var frontDegrees: Double { backIsUp ? 90 : upAngle }
    var backDegrees: Double { backIsUp ? upAngle : -90 }
    #endif

    /// Which face is up right now.
    var backIsUp: Bool {
        #if os(Android)
        return faceShowsBack ?? showsBack
        #else
        return showsBack
        #endif
    }

    /// The faces switch when the card is edge-on. A 1 ms tween rather than a zero-length one, so
    /// neither platform can treat it as "no animation" and drop the delay.
    var faceSwitch: Animation { .linear(duration: 0.001).delay(duration / 2) }

    var body: some View {
        ZStack {
            front()
                // A no-op, but an animatable one: in Fuse it takes any animated read still pending
                // from the parent's body (a padding or `.id` doesn't), which would otherwise attach
                // to the opacity below and fade the faces instead of switching them.
                .offset(x: 0, y: 0)
                .opacity(backIsUp ? 0 : 1)
                #if !os(Android)
                .animation(faceSwitch, value: showsBack)
                #endif
                .allowsHitTesting(!showsBack)
                #if os(Android)
                .accessibilityHidden(showsBack)
                #endif
                #if os(Android)
                .rotation3DEffect(.degrees(frontDegrees), axis: (x: 0, y: 1, z: 0))
                #else
                .rotation3DEffect(.degrees(isFlipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
                #endif
            back()
                .offset(x: 0, y: 0)
                .opacity(backIsUp ? 1 : 0)
                #if !os(Android)
                .animation(faceSwitch, value: showsBack)
                #endif
                .allowsHitTesting(showsBack)
                #if os(Android)
                .accessibilityHidden(!showsBack)
                #endif
                #if os(Android)
                .rotation3DEffect(.degrees(backDegrees), axis: (x: 0, y: 1, z: 0))
                #else
                .rotation3DEffect(.degrees(isFlipped ? 0 : -180), axis: (x: 0, y: 1, z: 0))
                #endif
        }
        #if os(Android)
        .onAppear { faceShowsBack = showsBack }
        .onChange(of: showsBack) { old, new in
            if faceShowsBack == nil { faceShowsBack = old }
            turn += 1
            let thisTurn = turn
            let half = duration / 2
            // First half: the face that's up turns away to edge-on, towards its resting side.
            withAnimation(.easeIn(duration: half)) { upAngle = old ? -90 : 90 }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(half * 1_000_000_000))
                guard thisTurn == turn else { return }
                // Second half: switch faces while edge-on, then the new face turns in flat.
                faceShowsBack = new
                upAngle = new ? -90 : 90
                withAnimation(.easeOut(duration: half)) { upAngle = 0 }
            }
        }
        #else
        // A reset that isn't animated (paging to the next card) snaps both faces at once instead
        // of holding a mirrored back for half a flip. Fuse has no transactions: Android callers
        // give the card a fresh `.id` on such resets instead (`PrepositionCardsView.flipEpoch`).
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
