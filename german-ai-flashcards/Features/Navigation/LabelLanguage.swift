//
//  LabelLanguage.swift
//  german-ai-flashcards
//
//  The language of the app's UI labels (Settings ▸ Appearance ▸ Beschriftungen · Labels):
//  Beide (both, the default: today's "Deutsch · English"), Deutsch, or English. Only chrome
//  follows it: tab labels, headings, screen and room titles, row names. The German being learned
//  (words, sentences, story text) never does.
//
//  Foundation-only and shared with Android (DieKarteiCore/core_files.txt). The SwiftUI
//  conveniences that read the setting live in LabelLanguage+SwiftUI.swift.
//
//  ── API (phase 2 sweeps ~820 literal "X · Y" strings through this; apply it mechanically) ──
//
//  Pure (any platform, any isolation):
//    BilingualLabel.text(de: "Hören", en: "Listening", mode: m)
//        .both    → "Hören · Listening"   (just "Hören" when en is nil, empty or the same word)
//        .german  → "Hören"
//        .english → "Listening"
//    BilingualLabel.text("Hören · Listening", mode: m)   a literal "DE · EN" string, split on the
//        first " · ". A string without " · " comes back unchanged in every mode.
//    BilingualLabel.single(de:en:mode:)   one word, never both: German in .both and .german,
//        English in .english. Tab labels and other tight places.
//    BilingualLabel.title(de:en:mode:) -> (primary: String, secondary: String?)
//        .both → ("Hören", "Listening"): German large, English small. Other modes: one line.
//    BilingualLabel.split("Hören · Listening") -> (de: "Hören", en: "Listening")?
//    LabelLanguage.current   the stored choice (`ui.labelLanguage`, through SharedDefaults).
//
//  SwiftUI (iOS/Mac, LabelLanguage+SwiftUI.swift), all live: they re-render when the setting changes.
//    BiText("Hören", "Listening")                Text(...) replacement for a label pair.
//    BiText("Hören · Listening")                 the same for a literal pair.
//    .biNavigationTitle("Hören", "Listening")     navigationTitle in the current mode.
//    BiTitle("Hören", "Listening")                a room/screen header: German large + English small.
//    BiSectionHeader("Zuletzt", "Recent")         a section header in the theme's header style.
//    String.bi(de, en)                            a String for places that need one outside a view
//                                                 body (alerts, accessibility); reads `current`.
//
//  Sweep rule of thumb: `Text("Zuletzt · Recent")` → `BiText("Zuletzt · Recent")`;
//  `.navigationTitle("Hören · Listening")` → `.biNavigationTitle("Hören", "Listening")`;
//  `Text("Zuletzt · Recent").themedSectionHeader()` → `BiSectionHeader("Zuletzt", "Recent")`.
//  Leave German content (a word, a sentence, a story title) alone.
//

import Foundation

/// Which language the UI labels show.
nonisolated enum LabelLanguage: String, CaseIterable, Identifiable, Sendable {
    /// "Deutsch · English", the app's look until now. The default.
    case both
    case german
    case english

    static let defaultsKey = "ui.labelLanguage"
    static let fallback: LabelLanguage = .both

    var id: String { rawValue }

    /// The picker's own label for this choice: "Beide", "Deutsch", "English".
    var pickerLabel: String {
        switch self {
        case .both: "Beide"
        case .german: "Deutsch"
        case .english: "English"
        }
    }

    /// The stored choice. Unknown or missing values read as `.both`.
    static var current: LabelLanguage {
        SharedDefaults.store.string(forKey: defaultsKey).flatMap(LabelLanguage.init(rawValue:)) ?? fallback
    }
}

/// Builds the label strings for a mode. Pure: same input, same output.
nonisolated enum BilingualLabel {
    /// The separator the app writes between the German and the English of a label.
    static let separator = " · "

    /// A German/English label pair in `mode`.
    static func text(de: String, en: String?, mode: LabelLanguage) -> String {
        let english = en?.trimmingCharacters(in: .whitespaces) ?? ""
        switch mode {
        case .german:
            return de
        case .english:
            return english.isEmpty ? de : english
        case .both:
            if english.isEmpty || english.caseInsensitiveCompare(de) == .orderedSame { return de }
            return de + separator + english
        }
    }

    /// A literal "Deutsch · English" label in `mode`. Strings without the separator are returned
    /// as they are (a lone German word, an English-only sentence).
    static func text(_ combined: String, mode: LabelLanguage) -> String {
        guard let parts = split(combined) else { return combined }
        return text(de: parts.de, en: parts.en, mode: mode)
    }

    /// One word where there is room for only one (tab labels): German unless the mode is English.
    static func single(de: String, en: String, mode: LabelLanguage) -> String {
        mode == .english ? en : de
    }

    /// A title's lines: in `.both`, German as the large line and English as the small one.
    static func title(de: String, en: String?, mode: LabelLanguage) -> (primary: String, secondary: String?) {
        let english = en?.trimmingCharacters(in: .whitespaces) ?? ""
        switch mode {
        case .german:
            return (de, nil)
        case .english:
            return (english.isEmpty ? de : english, nil)
        case .both:
            if english.isEmpty || english.caseInsensitiveCompare(de) == .orderedSame { return (de, nil) }
            return (de, english)
        }
    }

    /// Splits a literal "Deutsch · English" on its first separator. Nil when there is none or
    /// either side is empty.
    static func split(_ combined: String) -> (de: String, en: String)? {
        guard let range = combined.range(of: separator) else { return nil }
        let de = combined[..<range.lowerBound].trimmingCharacters(in: .whitespaces)
        let en = combined[range.upperBound...].trimmingCharacters(in: .whitespaces)
        guard !de.isEmpty, !en.isEmpty else { return nil }
        return (de, en)
    }
}
