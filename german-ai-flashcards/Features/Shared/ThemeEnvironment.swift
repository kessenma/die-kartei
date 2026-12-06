import SwiftUI

// Built into the Android app too: views and their state aren't `private`, which Skip can't bridge.

// Shared with the Android app (linked into DieKarteiAndroid/Sources/DieKartei/SharedViews).

// MARK: - Environment keys

private struct AppThemeKey: EnvironmentKey {
    static let defaultValue: AppTheme = .klar
}

private struct ModelThemeKey: EnvironmentKey {
    static let defaultValue: ModelTheme? = nil
}

private struct ThemedListIsPlainKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// The active app-wide theme. Injected once at the app root; read by every `.themed*` modifier.
    var appTheme: AppTheme {
        get { self[AppThemeKey.self] }
        set { self[AppThemeKey.self] = newValue }
    }

    /// The loaded model's brand theme, if any. Lets `.themedScreen()` resolve the tint for themes
    /// that defer their accent to the model (`klar`). Defaults to `nil` (no model / no override),
    /// which keeps Klar's tint at the system accent until the shell wires this in (Phase 2).
    var modelTheme: ModelTheme? {
        get { self[ModelThemeKey.self] }
        set { self[ModelThemeKey.self] = newValue }
    }

    /// True inside a list that `.themedListScreen(plain: true)` turned plain (Grundform on iOS):
    /// its rows draw the theme's own corner and inset themselves from the screen edge.
    var themedListIsPlain: Bool {
        get { self[ThemedListIsPlainKey.self] }
        set { self[ThemedListIsPlainKey.self] = newValue }
    }
}

// MARK: - Themed background

/// Paints the active theme's ground: a flat fill for most themes, plus Kritzel's ruled-paper lines.
/// Used behind `.themedScreen()`; also usable standalone where a raw themed surface is wanted.
struct ThemedBackground: View {
    @Environment(\.appTheme) var theme

    var body: some View {
        ZStack {
            Rectangle().fill(theme.screenBackground)
            if theme == .kritzel {
                RuledPaperOverlay()
            }
        }
    }
}

// `RuledPaperOverlay` (Kritzel's ruling, drawn with `Canvas`) is in its own file: Android has no
// `Canvas`, so the Android app gives that name its own view.

// MARK: - Screen

struct ThemedScreen: ViewModifier {
    @Environment(\.appTheme) var theme
    @Environment(\.modelTheme) var model

    func body(content: Content) -> some View {
        content
            #if os(macOS)
            .modifier(MacReadableColumn())
            #endif
            .background(ThemedBackground().ignoresSafeArea())
            .fontDesign(theme.bodyDesign)     // nil is a no-op; only Sanft rounds its body
            .tint(theme.accent(model: model))
    }
}

#if os(macOS)
/// On a wide Mac window, a phone-shaped screen reads as a centred column instead of rows stretched
/// edge to edge. Safe-area padding rather than a narrower frame, so the themed ground still runs
/// under the whole window (`contentMargins` would keep the scroll bar at the edge too, but a Mac
/// `List` ignores it). Every themed screen gets it here.
private struct MacReadableColumn: ViewModifier {
    @Environment(\.macReadableWidth) var readableWidth
    @State var width: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .safeAreaPadding(.horizontal, max(0, (width - readableWidth) / 2))
            // The padding narrows the toolbar's scroll-edge effect to the column too, which draws a
            // short band under the title bar; the window's own title bar is enough of an edge.
            .scrollEdgeEffectHidden(true, for: .top)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

extension EnvironmentValues {
    /// The widest a themed screen's content grows on the Mac; the Settings window turns it off.
    @Entry var macReadableWidth: CGFloat = 760
}
#endif

// MARK: - Card

struct ThemedCard: ViewModifier {
    @Environment(\.appTheme) var theme

    func body(content: Content) -> some View {
        let shadow = theme.cardShadow
        #if os(Android)
        // SkipUI draws a shadow as a second copy of the content (its Shadowed.kt), so a text field
        // in a card was there twice: two focus targets on one `@FocusState` took focus from each
        // other every frame (the Hören fields). The shadow goes on the card's shape instead.
        return content
            .background(
                RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous)
                    .fill(theme.surface)
                    .shadow(color: shadow.color, radius: shadow.radius, y: shadow.y)
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous)
                    .strokeBorder(theme.cardBorderColor, lineWidth: theme.cardBorderWidth)
            )
            .rotationEffect(theme.cardRotation)
        #else
        return content
            .background(
                RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous)
                    .fill(theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous)
                    .strokeBorder(theme.cardBorderColor, lineWidth: theme.cardBorderWidth)
            )
            .shadow(color: shadow.color, radius: shadow.radius, y: shadow.y)
            .rotationEffect(theme.cardRotation)
        #endif
    }
}

// MARK: - List row

/// The `List`/`Form` counterpart to `.themedCard()`. A grouped row already has a system-drawn
/// background, so a card *inside* it would double-draw; this replaces that background instead.
///
/// Each row becomes its **own** card rather than one slab per section: inset a hair vertically, and
/// with the system separator hidden — a hairline drawn across the gap between two rounded surfaces
/// (or on top of Kritzel's ink line) reads as a mistake. On Klar it does nothing at all, so grouped
/// screens keep the exact system chrome — separators, insets, selection highlights — they have today.
struct ThemedListRow: ViewModifier {
    @Environment(\.appTheme) var theme
    @Environment(\.themedListIsPlain) var isPlain

    func body(content: Content) -> some View {
        if theme == .klar {
            content
        } else if isPlain {
            // A plain list has no section clip, so the card takes the theme's true corner. Rows run
            // edge to edge there: the card insets itself by the grouped list's margin and the
            // content follows it in, so text keeps its distance from the border.
            content
                .padding(.horizontal, ThemedPlainList.margin)
                .listRowSeparator(.hidden)
                .listRowBackground(
                    RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous)
                        .fill(theme.surface)
                        .overlay(
                            RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous)
                                .strokeBorder(theme.cardBorderColor, lineWidth: theme.cardBorderWidth)
                        )
                        .padding(.vertical, 2)
                        .padding(.horizontal, ThemedPlainList.margin)
                )
        } else {
            content
                .listRowSeparator(.hidden)
                .listRowBackground(
                    // `groupedRowRadius` (≥ the section clip), not `cornerRadius`: a grouped section
                    // is clipped to a rounded rect we don't control (~21pt on iOS 27), so a squarer
                    // border gets its outer corners cut into an unstroked "ear" on the section's
                    // first and last rows. Matching the clip makes the border follow the rounded
                    // corner cleanly. Free-standing `.themedCard()` stays square.
                    RoundedRectangle(cornerRadius: theme.groupedRowRadius, style: .continuous)
                        .fill(theme.surface)
                        .overlay(
                            RoundedRectangle(cornerRadius: theme.groupedRowRadius, style: .continuous)
                                .strokeBorder(theme.cardBorderColor, lineWidth: theme.cardBorderWidth)
                        )
                        .padding(.vertical, 2)
                )
        }
    }
}

/// A `List` that lets the themed ground behind it show through. Klar keeps the system grouped
/// background, since its ground *is* that background and hiding it would lose the inset chrome.
///
/// `plain`: on a theme whose `usesPlainLists` is set (Grundform), the list leaves grouped chrome
/// for `.plain` on iOS, so its rows are square cards rather than rows cut by the grouped section's
/// rounded clip. Every other theme, the Mac and Android keep the list exactly as it was.
struct ThemedListBackground: ViewModifier {
    @Environment(\.appTheme) var theme
    var plain = false

    func body(content: Content) -> some View {
        styled(content)
            #if os(macOS)
            // The readable column's margins show the themed ground; a list's own background
            // would stop at the column and draw a second, slightly different panel.
            .scrollContentBackground(.hidden)
            #else
            .scrollContentBackground(theme == .klar ? .visible : .hidden)
            #endif
            .themedScreen()
            .macSheetSize()
    }

    @ViewBuilder
    func styled(_ content: Content) -> some View {
        #if os(iOS)
        if plain && theme.usesPlainLists {
            content
                .listStyle(.plain)
                .environment(\.themedListIsPlain, true)
        } else {
            // Set, not inherited: a grouped screen pushed from a plain one keeps its grouped rows.
            content.environment(\.themedListIsPlain, false)
        }
        #else
        content
        #endif
    }
}

/// Spacing of the plain themed list (Grundform's tab roots).
enum ThemedPlainList {
    /// How far a row card sits in from the screen edge: the grouped list's own section margin.
    static let margin: CGFloat = 16
}

/// For a row or header in a themed list that isn't a card (a picker row, the Library legend): in a
/// plain list it lines up with the cards; anywhere else it does nothing.
struct ThemedPlainInset: ViewModifier {
    @Environment(\.themedListIsPlain) var isPlain

    func body(content: Content) -> some View {
        if isPlain {
            content
                .padding(.horizontal, ThemedPlainList.margin)
                .listRowSeparator(.hidden)
        } else {
            content
        }
    }
}

/// A section footer in a themed list. A plain list sets footers in body type and hands them the
/// section's row card (from `.themedListRow()` on the `Section`), so there it gets a grouped
/// footer's small grey type on the bare ground; in a grouped list it does nothing.
struct ThemedSectionFooter: ViewModifier {
    @Environment(\.themedListIsPlain) var isPlain

    func body(content: Content) -> some View {
        if isPlain {
            content
                .font(.footnote)
                .foregroundStyle(.secondary)
                .listRowBackground(Color.clear)
        } else {
            content
        }
    }
}

// MARK: - Section header

/// Klar passes the header straight through — a grouped `List` uppercases its headers by default,
/// and overriding `textCase` here would silently un-uppercase every screen that adopts this. The
/// identity themes take their own face (where they have one) and their own casing.
struct ThemedSectionHeader: ViewModifier {
    @Environment(\.appTheme) var theme

    @ViewBuilder
    func body(content: Content) -> some View {
        if theme == .klar {
            content
        } else {
            content
                .font(theme.hasDisplayFace ? theme.titleFont(13) : nil)
                .textCase(theme.uppercaseSectionHeaders ? .uppercase : nil)
                .tracking(theme.uppercaseSectionHeaders ? 1.5 : 0)
        }
    }
}

// MARK: - Text font helpers

struct ThemedTitle: ViewModifier {
    @Environment(\.appTheme) var theme
    let size: CGFloat
    func body(content: Content) -> some View { content.font(theme.titleFont(size)) }
}

struct ThemedNumber: ViewModifier {
    @Environment(\.appTheme) var theme
    let size: CGFloat
    func body(content: Content) -> some View { content.font(theme.numberFont(size)) }
}

/// For labels that **already have** a font in the current design — row titles, button captions,
/// stat figures. Only the themes with a display face of their own swap it out; Klar and Sanft keep
/// `base` untouched, which is what lets an existing screen adopt the theme without changing on the
/// baseline. Use `.themedTitle(_:)` instead when the caller wants a display face unconditionally.
struct ThemedLabel: ViewModifier {
    @Environment(\.appTheme) var theme
    let base: Font
    let size: CGFloat
    func body(content: Content) -> some View {
        content.font(theme.hasDisplayFace ? theme.titleFont(size) : base)
    }
}

// MARK: - Public API

extension View {
    /// Screen container: paints the themed ground, rounds body text where the theme wants it, and
    /// sets the tint. Replaces ad-hoc `.background(Color(.systemGroupedBackground))`. For a `List`/
    /// `Form`, pair with `.scrollContentBackground(.hidden)` so the themed ground shows through.
    /// A no-op-equivalent on Klar.
    func themedScreen() -> some View { modifier(ThemedScreen()) }

    /// Card/row surface: themed fill, border, corner radius, shadow, and Kritzel tilt. Replaces
    /// bespoke `RoundedRectangle` fills — use it on free-standing cards, not on `List` rows.
    func themedCard() -> some View { modifier(ThemedCard()) }

    /// The `List`-row form of `.themedCard()`: swaps the grouped row's system background for the
    /// theme's surface. A no-op on Klar. Apply to a row, or to a whole `Section` to cover its rows.
    func themedListRow() -> some View { modifier(ThemedListRow()) }

    /// Screen container for a `List`/`Form`: hides the scroll background (except on Klar, where it
    /// *is* the ground) and paints the themed one behind it. Use in place of `.themedScreen()` on
    /// grouped screens.
    func themedListScreen() -> some View { modifier(ThemedListBackground()) }

    /// `.themedListScreen()` for a tab root that goes plain on Grundform (iOS): square row cards on
    /// the ground instead of grouped sections. Pass `plain: true`; identical to the above elsewhere.
    func themedListScreen(plain: Bool) -> some View { modifier(ThemedListBackground(plain: plain)) }

    /// The size a sheet or popover opens at on the Mac. A Mac sheet takes its content's ideal size,
    /// and a `List` has none (it measures 0×0), so a `List` sheet opened as a bare title bar with
    /// nothing under it. An ideal size is only read when nothing proposes one: in the main window,
    /// a cover window or a split view the screen fills what it's given, as before. A no-op on iOS.
    /// `.themedListScreen()` applies it; a `List` sheet without that modifier needs it directly.
    func macSheetSize() -> some View {
        #if os(macOS)
        frame(idealWidth: 560, idealHeight: 660)
        #else
        self
        #endif
    }

    /// Lines a non-card row or header up with the row cards of a plain themed list; a no-op in a
    /// grouped one (so on Klar, the Mac and Android).
    func themedPlainInset() -> some View { modifier(ThemedPlainInset()) }

    /// Section-footer type in a plain themed list (grouped footers already look right).
    func themedSectionFooter() -> some View { modifier(ThemedSectionFooter()) }

    /// Section-header type: the theme's title face, uppercased with tracking on Grundform.
    func themedSectionHeader() -> some View { modifier(ThemedSectionHeader()) }

    /// The theme's title face at `size` — for headings and hero words.
    func themedTitle(_ size: CGFloat) -> some View { modifier(ThemedTitle(size: size)) }

    /// The theme's numeral face at `size` — for big streak counts and scores.
    func themedNumber(_ size: CGFloat) -> some View { modifier(ThemedNumber(size: size)) }

    /// Re-fonts an existing label: `base` on Klar and Sanft, the theme's display face at `size` on
    /// Kritzel and Grundform. The migration workhorse — it themes a screen's type without moving
    /// the baseline. Pass the font the label already used as `base`.
    func themedLabel(_ base: Font, size: CGFloat) -> some View {
        modifier(ThemedLabel(base: base, size: size))
    }
}

// MARK: - Foundation proof preview

/// Throwaway proof that `titleFont` renders per theme: SF on System, SF Rounded on Soft,
/// Noteworthy on Notebook, Futura on Bauhaus — and that the ground/card tokens differ. Remove once
/// real screens carry their own four-theme previews.
// Android has no #Preview macro, and this file is also built into the Android app.
#if !os(Android)
#Preview("Theme foundation") {
    ScrollView {
        VStack(spacing: 0) {
            ForEach(AppTheme.allCases) { theme in
                VStack(alignment: .leading, spacing: 8) {
                    Text(theme.label.uppercased())
                        .font(.caption).foregroundStyle(.secondary)
                    Text("Hallo, Welt")
                        .themedTitle(28)
                    Text("128")
                        .themedNumber(40)
                        .foregroundStyle(theme.accent(model: nil))
                    HStack(spacing: 6) {
                        ForEach(Gender.allCases) { g in
                            Text(g.article)
                                .font(.headline)
                                .foregroundStyle(g.color)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .themedCard()
                .padding()
                .frame(maxWidth: .infinity)
                .background(theme.screenBackground)
                .environment(\.appTheme, theme)
            }
        }
    }
}
#endif
