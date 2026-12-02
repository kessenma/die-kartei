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

extension View {
    /// A line of text whose words change in place (a status subtitle) cross-fades from the old
    /// words to the new. iOS: `.contentTransition(.opacity)`, exactly as before. Android, where
    /// `contentTransition` does nothing: the text keyed by `value` in a lone `ZStack` (as
    /// `transitionSlot()`), so SkipUI fades the old one out and the new one in. Keep the
    /// `.animation(_:value:)` that drives it on the parent. UI_POLISH.md Phase M5.
    @ViewBuilder
    func crossFadeText<V: Hashable>(_ value: V) -> some View {
        #if os(Android)
        ZStack { self.id(value).transition(.opacity) }
        #else
        self.contentTransition(.opacity)
        #endif
    }
}
