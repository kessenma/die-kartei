import SwiftUI

// Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews).

#if os(Android)
/// Android's stand-in: SkipUI has no `GeometryEffect`, so a miss doesn't shake there. It still
/// dims the other answers, fills the right one in its colour and buzzes.
struct ShakeEffect: ViewModifier {
    var shakes: CGFloat

    func body(content: Content) -> some View { content }
}
#else
/// A quick horizontal shake for wrong answers — feedback without using red. Used by the
/// der/die/das game and the Kasus (preposition) drill.
struct ShakeEffect: GeometryEffect {
    var shakes: CGFloat
    var animatableData: CGFloat {
        get { shakes }
        set { shakes = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: sin(shakes * .pi * 6) * 6, y: 0))
    }
}
#endif
