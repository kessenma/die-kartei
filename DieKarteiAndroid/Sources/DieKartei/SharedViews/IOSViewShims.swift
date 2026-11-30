// What the iOS view files linked into this folder read from the iOS app and that Android doesn't
// have yet: the theme (`AppTheme`, `\.appTheme`, `.themedListRow()`, `.themedListScreen()`) and an
// article's colour. Android-only: the iOS target never compiles this file.
//
// The theme part is a stand-in with Klar's values only (iOS's default theme), so a shared view
// looks as it does on iOS with Klar. Task 2.2 links iOS's real `AppTheme` and `ThemeEnvironment`;
// delete those parts here then.

import SwiftUI
@testable import DieKarteiCore

/// Klar, iOS's default theme, with the tokens the linked views read. iOS: `Models/AppTheme.swift`.
enum AppTheme: String {
    case klar

    /// A small inner shape's radius: Klar leaves the design's radius as it is.
    func innerRadius(_ base: CGFloat) -> CGFloat { base }

    /// Klar's pills are capsules.
    var pillShape: Capsule { Capsule() }
}

struct AppThemeKey: EnvironmentKey {
    static let defaultValue: AppTheme = .klar
}

extension EnvironmentValues {
    var appTheme: AppTheme {
        get { self[AppThemeKey.self] }
        set { self[AppThemeKey.self] = newValue }
    }
}

extension View {
    /// iOS: swaps a list row's background for the theme's surface; a no-op on Klar.
    func themedListRow() -> some View { self }

    /// iOS: paints the themed ground behind a List; on Klar the system ground is the theme's.
    func themedListScreen() -> some View { self }
}

extension View {
    /// SwiftUI's `accessibilityLabel(_: some StringProtocol)`. SkipFuseUI declares it without
    /// `isEnabled`'s default, so iOS's `.accessibilityLabel(String(letter))` finds no match.
    @_disfavoredOverload
    func accessibilityLabel<S: StringProtocol>(_ label: S) -> some View {
        accessibilityLabel(Text(label))
    }
}

extension ShapeStyle where Self == HierarchicalShapeStyle {
    /// SwiftUI's third level (faded text). SkipFuseUI marks it unavailable and its levels can't be
    /// built from outside, so it falls back to `.secondary`: one step darker than iOS's, still
    /// lighter than the text around it. Shadows SkipFuseUI's unavailable one in this module.
    static var tertiary: HierarchicalShapeStyle { .secondary }
}

extension GermanArticle {
    /// The article's identity colour, as iOS's `GrammarPalette` (`GenderPalette`). Light mode's:
    /// a computed property can't see the colour scheme, and both shades read on either ground.
    var color: Color { AndroidPalette.gender(gender, dark: false) }
}
