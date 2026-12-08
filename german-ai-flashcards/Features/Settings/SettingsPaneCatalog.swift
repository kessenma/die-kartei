import Foundation

/// One screen under Settings: its group, title and icon.
///
/// Listed once so the iPhone's Settings list, the Mac's Settings window and the Android app's
/// Settings tab can't drift apart: a new setting is a new case here, and each shows it. Which panes
/// a platform has, their summaries and their screens live with each app (`SettingsPane.swift` on
/// iOS and the Mac, `SettingsPane+Android.swift` on Android).
enum SettingsPane: String, CaseIterable, Identifiable, Hashable {
    // There's no sign-in: sync rides on the device's Apple Account. The row says whether it's on;
    // the screen behind it says why not and what to do.
    case sync
    case appearance, reminders, voice
    // Setup only: iOS gives an app no way to enable its own keyboard, so this screen explains where
    // the switch lives and reports whether it's been flipped. The Mac has no keyboard extension.
    case keyboard
    // Its Mac stand-in: the Services menu items and the Schreibhilfe panel. Mac only.
    case writingHelper
    case gamification
    // First in Learning, because the three screens under it all inherit their level from here.
    case level, flashcards, conversation, stories
    // Model status lives on the model row: while a model downloads or loads, it carries the same
    // badge as the Settings tab. Speicher is what the app holds, plus the log of crashes and memory
    // warnings: the place to look (and copy from) when the app closed by itself.
    case model, memory
    // First in About: the docs site, the website and the privacy policy, as links.
    case help
    case whatsNew, sources, feedback
    // DEBUG and TestFlight only; an App Store build has no Developer section at all.
    case developer

    enum Group: String, CaseIterable, Identifiable {
        case account = "Account", app = "App", learning = "Learning", model = "Model"
        case about = "About", developer = "Developer"
        var id: String { rawValue }

        /// The section header in the label language (Beide: as before, English).
        var title: String {
            let de: String = switch self {
            case .account: "Konto"
            case .app: "App"
            case .learning: "Lernen"
            case .model: "Modell"
            case .about: "Über"
            case .developer: "Entwickler"
            }
            return BilingualLabel.choose(both: rawValue, de: de, en: rawValue)
        }
    }

    var id: String { rawValue }

    var group: Group {
        switch self {
        case .sync: .account
        case .appearance, .reminders, .voice, .keyboard, .writingHelper, .gamification: .app
        case .level, .flashcards, .conversation, .stories: .learning
        case .model, .memory: .model
        case .help, .whatsNew, .sources, .feedback: .about
        case .developer: .developer
        }
    }

    /// The row's name in the label language. Beide keeps the names as they were (English, or the
    /// German · English pair); Deutsch and English show one language.
    var title: String {
        let name = names
        return name.both.contains(BilingualLabel.separator)
            ? BilingualLabel.text(name.both)
            : BilingualLabel.choose(both: name.both, de: name.de, en: name.both)
    }

    /// Beide's name and the German one.
    private var names: (both: String, de: String) {
        switch self {
        case .sync: ("iCloud Sync", "iCloud-Sync")  // android-copy-ok: the iOS pane's name, listed on Android as not there yet
        case .appearance: ("Appearance", "Darstellung")
        case .reminders: ("Reminders", "Erinnerungen")
        case .voice: ("Voice", "Stimme")
        case .keyboard: ("Tastatur · Keyboard", "Tastatur")
        case .writingHelper: ("Schreibhilfe · Writing helper", "Schreibhilfe")
        case .gamification: ("Gamification", "Gamification")
        case .level: ("Your Level", "Dein Niveau")
        case .flashcards: ("Flashcards", "Karteikarten")
        case .conversation: ("Conversation", "Gespräche")
        case .stories: ("Stories", "Geschichten")
        case .model: ("Model & Downloads", "Modell & Downloads")
        case .memory: ("Speicher · Memory", "Speicher")
        case .help: ("Help & Docs", "Hilfe & Doku")
        case .whatsNew: ("What's New", "Neu")
        case .sources: ("Sources & Credits", "Quellen & Dank")
        case .feedback: ("Send Feedback", "Feedback senden")
        case .developer: ("Screenshot Data", "Screenshot-Daten")
        }
    }

    var systemImage: String {
        switch self {
        case .sync: "icloud"
        case .appearance: "paintpalette"
        case .reminders: "bell.badge"
        case .voice: "waveform"
        case .keyboard: "keyboard"
        case .writingHelper: "text.badge.checkmark"
        case .gamification: "gamecontroller"
        case .level: "figure.stairs"
        case .flashcards: "rectangle.stack"
        case .conversation: "bubble.left.and.bubble.right"
        case .stories: "book.pages"
        case .model: "cpu"
        case .memory: "memorychip"
        case .help: "questionmark.circle"
        case .whatsNew: "sparkles"
        case .sources: "doc.text.magnifyingglass"
        case .feedback: "envelope"
        case .developer: "hammer"
        }
    }
}
