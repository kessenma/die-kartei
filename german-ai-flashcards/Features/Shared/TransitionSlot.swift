import SwiftUI

// Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews).

extension View {
    /// A slot for a view that comes and goes with a `.transition` (a verdict card, a summary, a
    /// hint line). Give the conditional view an `.id`.
    ///
    /// SkipUI runs a `.transition` (and the default fade) only in a stack whose every child has an
    /// `.id`: next to an un-id'd sibling, or straight in an `if` of a parent stack, the view pops in
    /// and out. On Android the content therefore sits alone in its own `ZStack`. On iOS it returns
    /// the view unchanged, so the layout (no empty stack, no extra spacing) and the animation stay
    /// exactly as they were.
    @ViewBuilder
    func transitionSlot() -> some View {
        #if os(Android)
        ZStack { self }
        #else
        self
        #endif
    }
}

extension Animation {
    /// `.snappy(duration:)` on iOS; on Android an ease-out of the same length (Material: easing
    /// out for things entering). SkipUI plays every spring as an EaseInOutBack tween whose wind-up
    /// keeps a view fading or sliding into a `transitionSlot` invisible for about its first half.
    static func slotSnappy(duration: Double) -> Animation {
        #if os(Android)
        .easeOut(duration: duration)
        #else
        .snappy(duration: duration)
        #endif
    }
}
