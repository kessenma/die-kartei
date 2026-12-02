import SwiftUI

// Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews).

// A quick horizontal shake for wrong answers — feedback without using red. Used by the
// der/die/das game, the preposition game and (through `KasusShake`) every Kasus answer tile.
// The shake runs when `shakes` rises (animate it from 0 to 1, or count misses). With Reduce
// Motion (iOS) or Remove animations (Android) on, nothing moves; colour and haptics stay.
#if os(Android)
/// Android: SkipUI has no `GeometryEffect`, so the offset is stepped by hand: a task walks `dx`
/// through `steps` with a short linear animation each. The `.offset` reads this modifier's own
/// `dx`, which is what Fuse needs to animate it (a value passed in from the parent would snap).
struct ShakeEffect: ViewModifier {
    var shakes: CGFloat
    /// The widest swing, in points.
    var amplitude: CGFloat = 6

    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State var dx: CGFloat = 0
    @State var run = 0

    /// Left, right, a smaller left and right, settle: about iOS's sine (3 swings in ~0.4 s).
    static let steps: [CGFloat] = [-1, 1, -0.7, 0.7, -0.3, 0]
    static let stepNanos: UInt64 = 60_000_000

    func body(content: Content) -> some View {
        content
            .offset(x: dx)
            // A view that comes in already wrong (the ending blocks' wrong block) shakes too.
            .onAppear { if shakes > 0 { start() } }
            .onChange(of: shakes) { old, new in
                if new > old { start() }
            }
            .task(id: run) {
                guard run > 0 else { return }
                for step in Self.steps {
                    withAnimation(.linear(duration: 0.06)) { dx = step * amplitude }
                    try? await Task.sleep(nanoseconds: Self.stepNanos)
                    if Task.isCancelled { return }
                }
            }
    }

    func start() {
        guard !reduceMotion else { return }
        run += 1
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
