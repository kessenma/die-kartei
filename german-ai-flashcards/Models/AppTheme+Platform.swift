import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// The parts of the theme that are UIKit's: system colours, the installed-font check, and colours
// that follow light/dark mode. `AppTheme.swift` and `ThemeEnvironment.swift` are shared with the
// Android app; its own `AppTheme+Platform.swift` (DieKarteiAndroid/Sources/DieKartei/SharedViews)
// gives the same names Android values.

// MARK: - System colours

/// The system colours the theme tokens use, by name.
nonisolated enum ThemeSystemColor {
    /// A plain screen's ground (the recruiter warm-up under Klar).
    static var background: Color { Color(.systemBackground) }
    /// Klar's screen ground.
    static var groupedBackground: Color { Color(.systemGroupedBackground) }
    /// Klar's card and row fill.
    static var secondaryGroupedBackground: Color { Color(.secondarySystemGroupedBackground) }
    /// Klar's picker swatches.
    static var gray4: Color { Color(.systemGray4) }
    static var gray2: Color { Color(.systemGray2) }
    /// The empty part of a progress bar (the games' round bar).
    static var gray5: Color { Color(.systemGray5) }
    /// A wrong or close mark's badge (the Kasus chips' ✗ and half circle).
    static var gray: Color { Color(.systemGray) }
    /// A card floating over a screen (the games' round summary): the regular material.
    static var overlayCard: some ShapeStyle { Material.regularMaterial }
    /// A card on a plain screen that iOS draws in the regular material (the placement check's
    /// question and choices, the onboarding wizard's panels).
    static var materialCard: some ShapeStyle { Material.regularMaterial }
    /// A small pill's fill (the rules sheet's "formal" tag).
    static var tertiaryFill: Color { Color(.tertiarySystemFill) }
    /// An unbuilt layer of the pyramid glyph: the pill fill (Android's own glyph needs more).
    static var emptyLayer: Color { tertiaryFill }
    /// A tile on a plain screen (the Tips sheet's demo cards).
    static var secondaryBackground: Color { Color(.secondarySystemBackground) }
    /// Hairlines and quiet outlines.
    static var separator: Color { Color(.separator) }
    /// Third-level text and icons (an option nobody picked, in the placement review).
    static var tertiaryLabel: Color { Color(.tertiaryLabel) }
}

// MARK: - Font resolution

extension AppTheme {
    /// First PostScript name in `names` actually installed, as a `Font` at `size`; otherwise a
    /// system fallback. Guards with `UIFont(name:size:)` so we never emit the console warning
    /// `Font.custom` logs for a missing face, and so a renamed/absent face degrades gracefully
    /// instead of silently rendering SF with no signal.
    static func firstAvailable(
        _ names: [String],
        size: CGFloat,
        fallbackWeight: Font.Weight
    ) -> Font {
        for name in names where UIFont(name: name, size: size) != nil {
            return .custom(name, size: size)
        }
        return .system(size: size, weight: fallbackWeight)
    }
}

// MARK: - Color light/dark helper

extension Color {
    /// A color that resolves to `light` in light mode and `dark` in dark mode, each a 24-bit RGB
    /// hex literal. Lets each theme define its own dark tokens instead of naively inverting.
    /// `nonisolated` so the `nonisolated` theme/gender enums can build their tokens off the main actor.
    nonisolated init(light: UInt, dark: UInt) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(hexValue: dark)
                : UIColor(hexValue: light)
        })
    }
}

private extension UIColor {
    nonisolated convenience init(hexValue: UInt) {
        self.init(
            red: CGFloat((hexValue >> 16) & 0xFF) / 255,
            green: CGFloat((hexValue >> 8) & 0xFF) / 255,
            blue: CGFloat(hexValue & 0xFF) / 255,
            alpha: 1
        )
    }
}
