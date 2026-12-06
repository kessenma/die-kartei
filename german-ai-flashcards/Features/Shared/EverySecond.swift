import SwiftUI
#if canImport(Combine)
import Combine
#endif

// Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews).

extension View {
    /// Runs `action` once a second while the view is on screen: a round's clock.
    ///
    /// On iOS this is the `Timer.publish(every: 1)` the games used inline, held as `@State` in the
    /// modifier so a re-render doesn't rebuild the publisher and restart its interval (which can
    /// starve the tick). Android has no Combine; there a task sleeps a second between ticks and
    /// ends with the view.
    func onEverySecond(perform action: @escaping () -> Void) -> some View {
        modifier(EverySecond(action: action))
    }
}

struct EverySecond: ViewModifier {
    let action: () -> Void

    #if canImport(Combine)
    @State var ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    func body(content: Content) -> some View {
        content.onReceive(ticker) { _ in action() }
    }
    #else
    func body(content: Content) -> some View {
        content.task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { break }
                action()
            }
        }
    }
    #endif
}
