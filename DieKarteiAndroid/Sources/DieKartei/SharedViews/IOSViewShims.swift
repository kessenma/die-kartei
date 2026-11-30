// SwiftUI API the iOS view files linked into this folder use and that SkipFuseUI lacks or declares
// differently. One fix here covers every linked file. Android-only: the iOS target never compiles
// this file. (The theme's platform parts are in `AppTheme+Platform.swift`.)

import SwiftUI
@testable import DieKarteiCore

extension View {
    /// SwiftUI's `accessibilityLabel(_: some StringProtocol)`, for a String (a generic overload made
    /// `"…" + parts.joined(…)` ambiguous). SkipFuseUI declares it without
    /// `isEnabled`'s default, so iOS's `.accessibilityLabel(String(letter))` finds no match.
    @_disfavoredOverload
    func accessibilityLabel(_ label: String) -> some View {
        accessibilityLabel(Text(label))
    }
}

extension ShapeStyle where Self == HierarchicalShapeStyle {
    /// SwiftUI's third level (faded text). SkipFuseUI marks it unavailable and its levels can't be
    /// built from outside, so it falls back to `.secondary`: one step darker than iOS's, still
    /// lighter than the text around it. Shadows SkipFuseUI's unavailable one in this module.
    static var tertiary: HierarchicalShapeStyle { .secondary }
}

extension InsettableShape {
    /// A border in one colour. SkipFuseUI's two generic `strokeBorder`s and its two `opacity`s
    /// (Color's and ShapeStyle's) make `strokeBorder(accent.opacity(0.4), …)` ambiguous; with a
    /// `Color` overload the expression has one reading, as on iOS.
    func strokeBorder(_ color: Color, lineWidth: CGFloat = 1) -> some View {
        strokeBorder(AnyShapeStyle(color), lineWidth: lineWidth)
    }
}

// Only in the Android build: the Skip project's iOS build has SwiftUI's own, and these would make
// the calls ambiguous there.
#if os(Android)
extension View {
    /// SkipFuseUI marks View's `monospacedDigit()` unavailable. Android's Roboto already sets
    /// digits at one width, so ticking numbers don't jitter: a no-op is the same look.
    func monospacedDigit() -> some View { self }

    /// SkipFuseUI marks `controlSize` unavailable; Material has one control size, so the shared
    /// files' `.controlSize(.small)` draws at Android's size.
    func controlSize(_ controlSize: ControlSize) -> some View { self }
}

// MARK: - TimelineView

/// SwiftUI's `TimelineView(.periodic(from:by:))`, which SkipFuseUI doesn't have: the content is
/// redrawn with the current date every `interval` seconds while the view is on screen. Only the
/// periodic schedule, the one the shared files use (an elapsed-time line).
struct TimelineView: View {
    struct Context { let date: Date }

    let schedule: PeriodicTimelineSchedule
    let content: (Context) -> AnyView
    @State var now = Date()

    init<Content: View>(_ schedule: PeriodicTimelineSchedule, @ViewBuilder content: @escaping (Context) -> Content) {
        self.schedule = schedule
        self.content = { AnyView(content($0)) }
    }

    var body: some View {
        content(Context(date: now))
            .task {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: UInt64(max(0.05, schedule.interval) * 1_000_000_000))
                    now = Date()
                }
            }
    }
}

struct PeriodicTimelineSchedule {
    let start: Date
    let interval: TimeInterval

    static func periodic(from start: Date, by interval: TimeInterval) -> PeriodicTimelineSchedule {
        PeriodicTimelineSchedule(start: start, interval: interval)
    }
}
#endif
