@testable import DieKarteiCore
import SwiftUI

// The label language on Android (Settings ▸ Appearance ▸ Beschriftungen · Labels; docs/NAVIGATION.md).
// The same API as iOS's LabelLanguage+SwiftUI.swift (BiText, BiSectionHeader, BiTitle,
// .biNavigationTitle, String.bi), written for Skip: no `private` stored properties (they can't be
// bridged), no private view types. So iOS views linked into this module (shared_views.txt) that use
// these helpers compile here unchanged. Don't link the iOS file as well: the names would clash.
//
// Every helper reads `ui.labelLanguage` through @AppStorage (Skip's SharedPreferences, the store
// `SharedDefaults` reads too), so a change in Settings redraws the labels at once. Only chrome
// follows it; the German being learned never does.

/// A German/English label pair as text, in the current label language.
/// `BiText("Hören", "Listening")` or `BiText("Hören · Listening")`.
struct BiText: View {
    let de: String
    let en: String?
    @AppStorage(LabelLanguage.defaultsKey) var mode: LabelLanguage = LabelLanguage.fallback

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

    /// A literal "Deutsch · English" header.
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
        BiText(de, en).themedSectionHeader()
    }
}

/// A screen or room header: German large with the English small beside it in Beide, one word in
/// Deutsch or English.
struct BiTitle: View {
    let de: String
    let en: String?
    var size: CGFloat = 30
    @AppStorage(LabelLanguage.defaultsKey) var mode: LabelLanguage = LabelLanguage.fallback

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
            if let secondary = parts.secondary {
                Text(verbatim: secondary)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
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

/// `.biNavigationTitle`'s modifier (internal, not private: Skip can't bridge a private view type).
struct BiNavigationTitle: ViewModifier {
    let de: String
    let en: String?
    @AppStorage(LabelLanguage.defaultsKey) var mode: LabelLanguage = LabelLanguage.fallback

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

    /// A literal "Deutsch · English" label as a String in the stored mode.
    static func bi(_ combined: String) -> String {
        BilingualLabel.text(combined, mode: LabelLanguage.current)
    }
}
