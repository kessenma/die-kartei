import SwiftUI

// Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews).

// A quick horizontal shake for wrong answers — feedback without using red. Used by the
// der/die/das game, the preposition game and (through `KasusShake`) every Kasus answer tile.
// The shake runs when `shakes` rises (animate it from 0 to 1, or count misses). With Reduce
// Motion (iOS) or Remove animations (Android) on, nothing moves; colour and haptics stay.
#if os(Android)
/// Android: SkipUI has no `GeometryEffect`, so the path is built from six offsets, one per leg
/// (left, right, a smaller left and right, settle), each a linear tween that starts when the one
/// before it ends (`.delay`). Compose's clock runs the whole shake: stepping one offset from a
/// task came out late and coalesced on the emulator. Each `.offset` reads its own state, which
/// is what Fuse needs to animate it. The next shake runs the legs back to 0 (the same path,
/// mirrored), so nothing has to be reset without animation.
struct ShakeEffect: ViewModifier {
    var shakes: CGFloat
    /// The widest swing, in points.
    var amplitude: CGFloat = 6

    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State var leg0: CGFloat = 0
    @State var leg1: CGFloat = 0
    @State var leg2: CGFloat = 0
    @State var leg3: CGFloat = 0
    @State var leg4: CGFloat = 0
    @State var leg5: CGFloat = 0
    /// Whether the legs sit at their ends (the last shake ran out) or at 0.
    @State var ranOut = false

    /// The points the shake passes through, in amplitudes: about iOS's 3 swings in ~0.4 s.
    static let path: [CGFloat] = [0, -1, 1, -0.7, 0.7, -0.3, 0]
    static let legSeconds = 0.065

    func body(content: Content) -> some View {
        content
            .offset(x: leg0)
            .offset(x: leg1)
            .offset(x: leg2)
            .offset(x: leg3)
            .offset(x: leg4)
            .offset(x: leg5)
            // A view that comes in already wrong (the ending blocks' wrong block) shakes too.
            .onAppear { if shakes > 0 { start() } }
            .onChange(of: shakes) { old, new in
                if new > old { start() }
            }
    }

    func start() {
        guard !reduceMotion else { return }
        let out = !ranOut
        ranOut = out
        func end(_ i: Int) -> CGFloat { out ? (Self.path[i + 1] - Self.path[i]) * amplitude : 0 }
        func leg(_ i: Int) -> Animation { .linear(duration: Self.legSeconds).delay(Double(i) * Self.legSeconds) }
        withAnimation(leg(0)) { leg0 = end(0) }
        withAnimation(leg(1)) { leg1 = end(1) }
        withAnimation(leg(2)) { leg2 = end(2) }
        withAnimation(leg(3)) { leg3 = end(3) }
        withAnimation(leg(4)) { leg4 = end(4) }
        withAnimation(leg(5)) { leg5 = end(5) }
    }
}
#else
struct ShakeEffect: ViewModifier {
    var shakes: CGFloat
    /// The widest swing, in points.
    var amplitude: CGFloat = 6

    @Environment(\.accessibilityReduceMotion) var reduceMotion

    func body(content: Content) -> some View {
        content.modifier(ShakeOffset(shakes: reduceMotion ? 0 : shakes, amplitude: amplitude))
    }
}

/// The shake itself: three sideways swings each time `shakes` animates by 1.
struct ShakeOffset: GeometryEffect {
    var shakes: CGFloat
    var amplitude: CGFloat
    var animatableData: CGFloat {
        get { shakes }
        set { shakes = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: sin(shakes * .pi * 6) * amplitude, y: 0))
    }
}
#endif

extension SensoryFeedback {
    /// A light tap (a slip: close, but not right; a beat): `.impact(weight: .light)` on iOS. SkipUI
    /// plays every `.impact` as a full-strength thud, as hard as an error, so Android uses
    /// `.selection`, its light tick.
    static var lightTap: SensoryFeedback {
        #if os(Android)
        .selection
        #else
        .impact(weight: .light)
        #endif
    }
}
