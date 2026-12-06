import SwiftUI

/// OpenRouter's own "Sign in with OpenRouter" button, drawn natively.
///
/// Mirrors the `brand-light` / `brand-dark` variants of OpenRouter's reference button (size `lg`):
/// https://github.com/OpenRouterTeam/sign-in-with-openrouter, `src/components/sign-in-button.tsx`
/// (MIT, commit cc13ec4, read 2026-12-04). Light: white, a neutral-300 border, neutral-900 text and
/// the Grape glyph; dark: neutral-950, a neutral-800 border, white text and the Volt glyph. Both
/// have an 8 pt corner, a faint shadow, the glyph left of the label, and the label in medium weight.
///
/// Where it parts from the web original, for the app: the label follows Dynamic Type (`.callout`
/// is the web button's 16 px at the default size) and wraps; the button is at least `lg`'s 48 pt
/// tall (over the 44 pt tap minimum) and fills the row; with Increase Contrast on, the border
/// darkens so the edge still reads.
///
/// The glyph is `openrouter-glyph` in Assets.xcassets: OpenRouter's brand-kit SVGs, unmodified
/// (copies of `brand/openrouter/glyph-{grape,volt}.svg`, from https://openrouter.ai/brand,
/// `…/brand/logos/transparent/glyph/svg/glyph-{grape,volt}.svg`, retrieved 2026-12-04; dark
/// appearance = Volt), kept as vectors at one scale. The kit's rule: "Please don't stretch, recolor,
/// or remix the marks", so it's only ever scaled to fit, never tinted.
struct OpenRouterSignInButton: View {
    let action: () -> Void

    /// The web button's glyph is 16 px beside 16 px text; it grows with the text here.
    @ScaledMetric(relativeTo: .callout) private var glyphSize: CGFloat = 16

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(decorative: "openrouter-glyph")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: glyphSize, height: glyphSize)
                Text("Sign in with OpenRouter")
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .buttonStyle(OpenRouterSignInButtonStyle())
        .accessibilityLabel(Text("Sign in with OpenRouter"))
    }
}

/// The colours, shape and states of OpenRouter's `brand-light` / `brand-dark` button.
struct OpenRouterSignInButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.isEnabled) private var isEnabled

    // Tailwind's neutral scale, as the reference button uses it.
    private static let neutral50 = Color(red: 0xFA / 255, green: 0xFA / 255, blue: 0xFA / 255)
    private static let neutral300 = Color(red: 0xD4 / 255, green: 0xD4 / 255, blue: 0xD4 / 255)
    private static let neutral500 = Color(red: 0x73 / 255, green: 0x73 / 255, blue: 0x73 / 255)
    private static let neutral800 = Color(red: 0x26 / 255, green: 0x26 / 255, blue: 0x26 / 255)
    private static let neutral900 = Color(red: 0x17 / 255, green: 0x17 / 255, blue: 0x17 / 255)
    private static let neutral950 = Color(red: 0x0A / 255, green: 0x0A / 255, blue: 0x0A / 255)

    func makeBody(configuration: Configuration) -> some View {
        let dark = colorScheme == .dark
        let highContrast = contrast == .increased
        // The web button's hover colours stand in for the pressed state.
        let fill = dark
            ? (configuration.isPressed ? Self.neutral900 : Self.neutral950)
            : (configuration.isPressed ? Self.neutral50 : Color.white)
        let border = highContrast ? Self.neutral500 : (dark ? Self.neutral800 : Self.neutral300)
        let shape = RoundedRectangle(cornerRadius: 8)

        return configuration.label
            .font(.callout.weight(.medium))
            .foregroundStyle(dark ? Color.white : Self.neutral900)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(shape.fill(fill).shadow(color: .black.opacity(0.05), radius: 1, y: 1))
            .overlay(shape.strokeBorder(border, lineWidth: 1))
            .contentShape(shape)
            .opacity(isEnabled ? 1 : 0.5)
    }
}

#Preview {
    VStack(spacing: 16) {
        OpenRouterSignInButton {}
        OpenRouterSignInButton {}.disabled(true)
        OpenRouterSignInButton {}.environment(\.colorScheme, .dark)
    }
    .padding()
}
