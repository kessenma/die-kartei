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
    let isFlipped: Bool
    /// Must match the `withAnimation` duration that drives the flip, or the faces switch off-edge.
    var duration: Double = FlipMotion.duration
    @ViewBuilder var front: () -> Front
    @ViewBuilder var back: () -> Back

    /// The faces switch when the card is edge-on. A 1 ms tween rather than a zero-length one, so
    /// neither platform can treat it as "no animation" and drop the delay.
    var faceSwitch: Animation { .linear(duration: 0.001).delay(duration / 2) }

    var body: some View {
        ZStack {
            front()
                .opacity(isFlipped ? 0 : 1)
                .animation(faceSwitch, value: isFlipped)
                .allowsHitTesting(!isFlipped)
                #if os(Android)
                .accessibilityHidden(isFlipped)
                #endif
                .rotation3DEffect(.degrees(isFlipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
            back()
                .opacity(isFlipped ? 1 : 0)
                .animation(faceSwitch, value: isFlipped)
                .allowsHitTesting(isFlipped)
                #if os(Android)
                .accessibilityHidden(!isFlipped)
                #endif
                .rotation3DEffect(.degrees(isFlipped ? 0 : -180), axis: (x: 0, y: 1, z: 0))
        }
        #if !os(Android)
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
    FlipCard(isFlipped: flipped) {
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
