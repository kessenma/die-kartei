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
