import SwiftUI

// Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews).

extension View {
    /// A column that stops growing at `max` points on wide screens (iPad), as `.frame(maxWidth:)`.
    /// On Android, SkipUI lays a finite `maxWidth` inside a ScrollView out at that full width, wider
    /// than a phone, so the column ran off both edges (its padding with it); there it keeps the
    /// screen's width.
    @ViewBuilder
    func readableWidth(_ max: CGFloat) -> some View {
        #if os(Android)
        self
        #else
        frame(maxWidth: max)
        #endif
    }
}
