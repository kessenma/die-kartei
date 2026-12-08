//
//  LabelLanguage+SwiftUI.swift
//  german-ai-flashcards
//
//  The SwiftUI side of the label language (LabelLanguage.swift holds the API notes and the pure
//  rules). Every helper here reads `ui.labelLanguage` through @AppStorage, so a change in
//  Settings ▸ Appearance redraws the labels at once.
//
//  iOS/Mac only: views Android compiles too (DieKarteiAndroid/shared_views.txt) use the
//  Foundation-only `BilingualLabel.text(_:)` instead.
//

import SwiftUI

/// A German/English label pair as text, in the current label language.
/// `BiText("Hören", "Listening")` or `BiText("Hören · Listening")`.
struct BiText: View {
    let de: String
    let en: String?
    /// Beide's wording when it isn't "de · en" (`BilingualLabel.choose`).
    var both: String? = nil
    @AppStorage(LabelLanguage.defaultsKey) private var mode: LabelLanguage = LabelLanguage.fallback

    init(_ de: String, _ en: String?) {
        self.de = de
        self.en = en
    }

    /// A literal "Deutsch · English" label.
    init(_ combined: String) {
        if let parts = BilingualLabel.split(combined) {
            de = parts.de
            en = parts.en
        } else {
            de = combined
            en = nil
        }
    }

    /// Three spellings: Beide, Deutsch, English.
    init(both: String, de: String, en: String) {
        self.de = de
        self.en = en
        self.both = both
    }

    var body: some View {
        if let both {
            Text(verbatim: BilingualLabel.choose(both: both, de: de, en: en ?? de, mode: mode))
        } else {
            Text(verbatim: BilingualLabel.text(de: de, en: en, mode: mode))
        }
    }
}

/// A section header in the theme's header style.
struct BiSectionHeader: View {
    let de: String
    let en: String?

    init(_ de: String, _ en: String?) {
        self.de = de
        self.en = en
    }

    /// A literal "Deutsch · English" header.
    init(_ combined: String) {
        let parts = BilingualLabel.split(combined)
        de = parts?.de ?? combined
        en = parts?.en
    }

    var body: some View {
        BiText(de, en).themedSectionHeader()
    }
}

/// A screen or room header: German large with the English small beside it in Beide, one word in
/// Deutsch or English.
struct BiTitle: View {
    let de: String
    let en: String?
    var size: CGFloat = 30
    @AppStorage(LabelLanguage.defaultsKey) private var mode: LabelLanguage = LabelLanguage.fallback

    init(_ de: String, _ en: String?, size: CGFloat = 30) {
        self.de = de
        self.en = en
        self.size = size
    }

    var body: some View {
        let parts = BilingualLabel.title(de: de, en: en, mode: mode)
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: parts.primary)
                .themedTitle(size)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let secondary = parts.secondary {
                Text(verbatim: secondary)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// `navigationTitle` in the current label language: "Hören · Listening", "Hören" or "Listening".
    func biNavigationTitle(_ de: String, _ en: String?) -> some View {
        modifier(BiNavigationTitle(de: de, en: en))
    }

    /// `navigationTitle` for a literal "Deutsch · English" title.
    func biNavigationTitle(_ combined: String) -> some View {
        let parts = BilingualLabel.split(combined)
        return modifier(BiNavigationTitle(de: parts?.de ?? combined, en: parts?.en))
    }
}

private struct BiNavigationTitle: ViewModifier {
    let de: String
    let en: String?
    @AppStorage(LabelLanguage.defaultsKey) private var mode: LabelLanguage = LabelLanguage.fallback

    func body(content: Content) -> some View {
        content.navigationTitle(BilingualLabel.text(de: de, en: en, mode: mode))
    }
}

extension String {
    /// A label pair as a String in the stored mode, for places outside a view body (alerts,
    /// accessibility labels). Not live: inside a view prefer `BiText`.
    nonisolated static func bi(_ de: String, _ en: String?) -> String {
        BilingualLabel.text(de: de, en: en, mode: LabelLanguage.current)
    }

    /// A literal "Deutsch · English" label as a String in the stored mode.
    nonisolated static func bi(_ combined: String) -> String {
        BilingualLabel.text(combined, mode: LabelLanguage.current)
    }
}

// MARK: - Controls with a live label pair
//
// `Button("Prüfen · Check") {…}` → `Button(bi: "Prüfen · Check") {…}`: the same control with a
// `BiText` title, so it follows the setting without the call site changing shape.

extension Button where Label == BiText {
    init(bi title: String, action: @escaping () -> Void) {
        self.init(action: action) { BiText(title) }
    }

    init(bi title: String, role: ButtonRole?, action: @escaping () -> Void) {
        self.init(role: role, action: action) { BiText(title) }
    }
}

extension SwiftUI.Label where Title == BiText, Icon == Image {
    init(bi title: String, systemImage: String) {
        self.init { BiText(title) } icon: { Image(systemName: systemImage) }
    }
}

extension Toggle where Label == BiText {
    init(bi title: String, isOn: Binding<Bool>) {
        self.init(isOn: isOn) { BiText(title) }
    }
}

extension Picker where Label == BiText {
    init(bi title: String, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content) {
        self.init(selection: selection, content: content) { BiText(title) }
    }
}

extension Menu where Label == BiText {
    init(bi title: String, @ViewBuilder content: () -> Content) {
        self.init(content: content) { BiText(title) }
    }
}

extension Section where Parent == BiText, Footer == EmptyView, Content: View {
    init(bi title: String, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { BiText(title) })
    }
}

extension NavigationLink where Label == BiText {
    init(bi title: String, @ViewBuilder destination: () -> Destination) {
        self.init(destination: destination) { BiText(title) }
    }
}

extension DisclosureGroup where Label == BiText {
    init(bi title: String, @ViewBuilder content: @escaping () -> Content) {
        self.init(content: content) { BiText(title) }
    }

    init(bi title: String, isExpanded: Binding<Bool>, @ViewBuilder content: @escaping () -> Content) {
        self.init(isExpanded: isExpanded, content: content) { BiText(title) }
    }
}
