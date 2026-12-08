//
//  LabelLanguage+SwiftUI.swift
//  german-ai-flashcards
//
//  The SwiftUI side of the label language (LabelLanguage.swift holds the API notes and the pure
//  rules). Every helper here reads `ui.labelLanguage` through @AppStorage, so a change in
//  Settings ▸ Appearance redraws the labels at once.
//

import SwiftUI

/// A German/English label pair as text, in the current label language.
/// `BiText("Hören", "Listening")` or `BiText("Hören · Listening")`.
struct BiText: View {
    let de: String
    let en: String?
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

    var body: some View {
        Text(verbatim: BilingualLabel.text(de: de, en: en, mode: mode))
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
    static func bi(_ de: String, _ en: String?) -> String {
        BilingualLabel.text(de: de, en: en, mode: LabelLanguage.current)
    }
}
