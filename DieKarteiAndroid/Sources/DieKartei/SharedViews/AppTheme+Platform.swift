// Android's side of the theme's platform parts: what iOS's `AppTheme+Platform.swift` (UIKit) and
// `RuledPaperOverlay.swift` (Canvas) give the shared `AppTheme.swift` / `ThemeEnvironment.swift`,
// plus `ThisDevice`, whose iOS file reads the hardware model. Android-only.

import SwiftUI

// MARK: - System colours

/// The system colours the theme tokens use. iOS has its UIKit grouped colours; Android takes the
/// Material surface its own screens sit on (`Color(.systemBackground)`, which follows light/dark
/// and the wallpaper's dynamic colours) and a faint tint of the text colour over it for a card.
enum ThemeSystemColor {
    /// A plain screen's ground (the recruiter warm-up under Klar): the surface.
    static var background: Color { Color(UIColor.systemBackground) }
    /// Klar's screen ground: Android's surface, so a shared screen sits on what the others do.
    static var groupedBackground: Color { Color(UIColor.systemBackground) }
    /// Klar's card and row fill: a step off the ground in both modes, as iOS's white-on-grey
    /// (light) and grey-on-black (dark) are.
    static var secondaryGroupedBackground: Color { Color.primary.opacity(0.06) }
    /// Klar's picker swatches (iOS light-mode values; the picker isn't on Android yet).
    static var gray4: Color { Color(hex: 0xD1D1D6) }
    static var gray2: Color { Color(hex: 0xAEAEB2) }
    /// The empty part of a progress bar (the games' round bar): iOS's systemGray5, both modes.
    static var gray5: Color { Color(light: 0xE5E5EA, dark: 0x2C2C2E) }
    /// A wrong or close mark's badge (the Kasus chips' ✗ and half circle): iOS's systemGray,
    /// the same in both modes.
    static var gray: Color { Color(hex: 0x8E8E93) }
    /// A card floating over a screen (the games' round summary). iOS's regular material blurs what's
    /// under it; Android's draws see-through with no blur, so the card is the opaque surface.
    static var overlayCard: Color { Color(UIColor.systemBackground) }
    /// A card on a plain screen that iOS draws in the regular material: Android's material draws
    /// the screen's own colour, so the card vanished; a step off the ground, as the card fill.
    static var materialCard: Color { Color.primary.opacity(0.06) }
    /// A small pill's fill: iOS's tertiarySystemFill is a grey at about 12 % (light) / 24 % (dark);
    /// the text colour at 10 % reads the same on either ground.
    static var tertiaryFill: Color { Color.primary.opacity(0.1) }
    /// An unbuilt layer of the pyramid glyph. iOS draws its big pyramid in 3D and keeps the glyph
    /// small; Android's Lernpyramide draws the glyph full size, where the pill fill all but vanished
    /// on the dark card. The text colour at 22 % reads on either ground.
    static var emptyLayer: Color { Color.primary.opacity(0.22) }
    /// A tile on a plain screen: as the card fill, a step off the ground.
    static var secondaryBackground: Color { Color.primary.opacity(0.06) }
    /// Hairlines and quiet outlines: iOS's separator is the text colour at about 30 %.
    static var separator: Color { Color.primary.opacity(0.3) }
    /// Third-level text and icons: iOS's tertiaryLabel is the text colour at about 30 %.
    static var tertiaryLabel: Color { Color.primary.opacity(0.3) }
}

// MARK: - Fonts

extension AppTheme {
    /// iOS checks the installed faces (Noteworthy, Futura) and falls back to the system font.
    /// Android ships neither, so it's always the fallback: Kritzel and Grundform titles read in
    /// the system face until their fonts are bundled.
    static func firstAvailable(_ names: [String], size: CGFloat, fallbackWeight: Font.Weight) -> Font {
        .system(size: size, weight: fallbackWeight)
    }
}

// MARK: - Light/dark colours

extension Color {
    /// iOS builds a dynamic UIColor. Android reads a colour asset with a light and a dark value,
    /// `ld-<light>-<dark>.colorset` in Module.xcassets/ThemeColors, generated for every
    /// `Color(light:dark:)` the shared files use (`scripts/android_colors.py`; check_android fails
    /// on a missing one).
    init(light: UInt, dark: UInt) {
        self.init(Self.lightDarkAssetName(light: light, dark: dark), bundle: .module)
    }

    static func lightDarkAssetName(light: UInt, dark: UInt) -> String {
        "ld-" + hex6(light) + "-" + hex6(dark)
    }

    private static func hex6(_ value: UInt) -> String {
        let s = String(value & 0xFFFFFF, radix: 16, uppercase: true)
        return String(repeating: "0", count: max(0, 6 - s.count)) + s
    }
}

// MARK: - Kritzel's ruling

/// iOS draws Kritzel's notebook lines with `Canvas`, which Android doesn't have. Kritzel isn't
/// offered on Android yet, so this draws nothing; redraw it with shapes when the theme picker comes.
struct RuledPaperOverlay: View {
    var body: some View { EmptyView() }
}

// MARK: - The device

/// The words copy uses for this device (iOS: "this iPhone", "iOS", "Settings").
enum ThisDevice {
    enum Kind: Sendable { case iPhone, iPad, mac, android }

    static let kind: Kind = .android
    static var name: String { "phone" }
    static var system: String { "Android" }
    static var settingsApp: String { "Settings" }
    static var isMac: Bool { false }
}
