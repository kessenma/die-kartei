//
//  NavigationModel.swift
//  german-ai-flashcards
//
//  The rooms navigation (docs/NAVIGATION.md): the five tabs Heute · Üben · Grammatik · Meins ·
//  Settings, the rooms under Üben, the kinds of things under Meins, and the rules the shells
//  follow (which tab pops on a re-tap, which keys the Mac's Go menu gets). Foundation-only and
//  shared with Android (DieKarteiCore/core_files.txt): Android flattens the iPad sidebar into a
//  plain bar, but the names, the order and the rules are these.
//

import Foundation

/// Which navigation the app shows: the rooms layout (new, default) or the classic four tabs.
/// Settings ▸ Appearance ▸ Navigation. The classic shell stays until the branch merges.
nonisolated enum NavLayout: String, CaseIterable, Identifiable, Sendable {
    case rooms
    case classic

    static let defaultsKey = "nav.layout"
    static let fallback: NavLayout = .rooms

    var id: String { rawValue }

    var pickerLabel: String {
        switch self {
        case .rooms: "Neu"
        case .classic: "Klassisch"
        }
    }

    static var current: NavLayout {
        SharedDefaults.store.string(forKey: defaultsKey).flatMap(NavLayout.init(rawValue:)) ?? fallback
    }
}

// MARK: - Rooms

/// A room: one skill (Wortschatz … Spiele) or one goal (Deutschkurs, Beruf). Every room follows
/// the same layout: Starten → Weiter → Deine … → Mehr.
nonisolated enum NavRoom: String, CaseIterable, Identifiable, Hashable, Sendable {
    case wortschatz, lesen, hoeren, sprechen, schreiben, spiele
    case deutschkurs, beruf

    var id: String { rawValue }

    var german: String {
        switch self {
        case .wortschatz: "Wortschatz"
        case .lesen: "Lesen"
        case .hoeren: "Hören"
        case .sprechen: "Sprechen"
        case .schreiben: "Schreiben"
        case .spiele: "Spiele"
        case .deutschkurs: "Deutschkurs"
        case .beruf: "Beruf"
        }
    }

    var english: String {
        switch self {
        case .wortschatz: "Vocabulary"
        case .lesen: "Reading"
        case .hoeren: "Listening"
        case .sprechen: "Speaking"
        case .schreiben: "Writing"
        case .spiele: "Games"
        case .deutschkurs: "Your class"
        case .beruf: "Job prep"
        }
    }

    var systemImage: String {
        switch self {
        case .wortschatz: "rectangle.stack"
        case .lesen: "book"
        case .hoeren: "ear"
        case .sprechen: "bubble.left.and.bubble.right"
        case .schreiben: "pencil.and.scribble"
        case .spiele: "gamecontroller"
        case .deutschkurs: "graduationcap"
        case .beruf: "briefcase"
        }
    }

    /// Deutschkurs and Beruf are goals (Ziele), the rest skills.
    var isGoal: Bool { self == .deutschkurs || self == .beruf }

    static var skills: [NavRoom] { allCases.filter { !$0.isGoal } }
    static var goals: [NavRoom] { allCases.filter(\.isGoal) }

    /// The "Deine …" heading of the room's own things.
    var yoursGerman: String {
        switch self {
        case .wortschatz: "Deine Decks"
        case .lesen: "Deine Texte"
        case .hoeren: "Deine Lieder"
        case .sprechen: "Deine Gespräche"
        case .schreiben: "Deine Einträge"
        case .spiele: "Deine Runden"
        case .deutschkurs: "Deine Kurse"
        case .beruf: "Deine Anzeigen"
        }
    }

    var yoursEnglish: String {
        switch self {
        case .wortschatz: "Your decks"
        case .lesen: "Your texts"
        case .hoeren: "Your songs"
        case .sprechen: "Your chats"
        case .schreiben: "Your entries"
        case .spiele: "Your rounds"
        case .deutschkurs: "Your courses"
        case .beruf: "Your job ads"
        }
    }
}

// MARK: - Meins

/// A kind of thing the learner made or saved, as listed in Meins.
nonisolated enum MeinsKind: String, CaseIterable, Identifiable, Hashable, Sendable {
    case decks, gespraeche, phrasen, geschichten, lieder, texte, tagebuch, schreibblaetter,
         bildermappe, handouts, stellenanzeigen

    var id: String { rawValue }

    var german: String {
        switch self {
        case .decks: "Decks"
        case .gespraeche: "Gespräche"
        case .phrasen: "Phrasen"
        case .geschichten: "Geschichten"
        case .lieder: "Lieder"
        case .texte: "Texte & Scans"
        case .tagebuch: "Tagebuch"
        case .schreibblaetter: "Schreibblätter"
        case .bildermappe: "Bildermappe"
        case .handouts: "Kurs-Handouts"
        case .stellenanzeigen: "Stellenanzeigen"
        }
    }

    var english: String {
        switch self {
        case .decks: "Decks"
        case .gespraeche: "Chats"
        case .phrasen: "Phrases"
        case .geschichten: "Stories"
        case .lieder: "Songs"
        case .texte: "Texts & scans"
        case .tagebuch: "Journal"
        case .schreibblaetter: "Writing sheets"
        case .bildermappe: "Drawings"
        case .handouts: "Handouts"
        case .stellenanzeigen: "Job ads"
        }
    }

    var systemImage: String {
        switch self {
        case .decks: "rectangle.stack"
        case .gespraeche: "bubble.left.and.bubble.right"
        case .phrasen: "text.quote"
        case .geschichten: "book.pages"
        case .lieder: "music.note.list"
        case .texte: "doc.text.magnifyingglass"
        case .tagebuch: "book.closed"
        case .schreibblaetter: "pencil.and.list.clipboard"
        case .bildermappe: "photo.on.rectangle.angled"
        case .handouts: "graduationcap"
        case .stellenanzeigen: "briefcase"
        }
    }

    /// The kinds that have something in them, in the fixed order, with their counts. Empty kinds
    /// hide: a learner who never wrote a song sees no Lieder row.
    static func visible(counts: [MeinsKind: Int]) -> [(kind: MeinsKind, count: Int)] {
        allCases.compactMap { kind in
            let count = counts[kind] ?? 0
            return count > 0 ? (kind, count) : nil
        }
    }
}

// MARK: - Tabs

/// One place in the rooms shell: a bar tab, or (in the iPad/Mac sidebar) a room or a kind.
nonisolated enum NavTab: Hashable, Sendable {
    case heute, ueben, grammatik, meins, settings
    case room(NavRoom)
    case kind(MeinsKind)

    /// The five tabs on the iPhone's bar, in order.
    static let barTabs: [NavTab] = [.heute, .ueben, .grammatik, .meins, .settings]

    /// "heute", "room:hoeren", "kind:decks": what is stored and what debug args take.
    var rawValue: String {
        switch self {
        case .heute: "heute"
        case .ueben: "ueben"
        case .grammatik: "grammatik"
        case .meins: "meins"
        case .settings: "settings"
        case .room(let room): "room:\(room.rawValue)"
        case .kind(let kind): "kind:\(kind.rawValue)"
        }
    }

    /// Reads `rawValue`; a bare room name ("hoeren") is accepted too, for the debug args.
    init?(rawValue: String) {
        switch rawValue {
        case "heute", "today": self = .heute
        case "ueben", "üben", "practice": self = .ueben
        case "grammatik", "grammar": self = .grammatik
        case "meins", "library": self = .meins
        case "settings", "einstellungen": self = .settings
        default:
            if rawValue.hasPrefix("room:"), let room = NavRoom(rawValue: String(rawValue.dropFirst(5))) {
                self = .room(room)
            } else if rawValue.hasPrefix("kind:"), let kind = MeinsKind(rawValue: String(rawValue.dropFirst(5))) {
                self = .kind(kind)
            } else if let room = NavRoom(rawValue: rawValue) {
                self = .room(room)
            } else {
                return nil
            }
        }
    }

    var german: String {
        switch self {
        case .heute: "Heute"
        case .ueben: "Üben"
        case .grammatik: "Grammatik"
        case .meins: "Meins"
        case .settings: "Einstellungen"
        case .room(let room): room.german
        case .kind(let kind): kind.german
        }
    }

    var english: String {
        switch self {
        case .heute: "Today"
        case .ueben: "Practice"
        case .grammatik: "Grammar"
        case .meins: "Library"
        case .settings: "Settings"
        case .room(let room): room.english
        case .kind(let kind): kind.english
        }
    }

    /// The tab's label: one word (German in Beide and Deutsch, English in English).
    func label(_ mode: LabelLanguage) -> String {
        BilingualLabel.single(de: german, en: english, mode: mode)
    }

    var systemImage: String {
        switch self {
        case .heute: "sun.max"
        case .ueben: "square.grid.2x2"
        case .grammatik: "checklist"
        case .meins: "tray.full"
        case .settings: "gearshape"
        case .room(let room): room.systemImage
        case .kind(let kind): kind.systemImage
        }
    }

    /// The bar tab a sidebar place belongs to: a room is under Üben, a kind under Meins.
    var barTab: NavTab {
        switch self {
        case .room: .ueben
        case .kind: .meins
        default: self
        }
    }

    /// Every tab behaves the same (audit ▸ 8): re-tapping it goes back to its first screen, and
    /// coming back from another tab finds it where you left it.
    var popsToRootOnReselect: Bool { true }
    var popsToRootOnArrival: Bool { false }
}

// MARK: - iPad / Mac sidebar

/// The sidebar's groups, top to bottom (Kyle, open question 1: every tab in a section, Settings
/// last, one-item sections are fine). SwiftUI lists loose tabs above all sections, so a tab
/// outside a section would jump to the top: every place sits in one of these. The iPhone bar
/// and Android keep the five tabs and never see this.
nonisolated enum NavSidebarSection: String, CaseIterable, Identifiable, Sendable {
    case heute, ueben, ziele, grammatik, meins, settings

    var id: String { rawValue }

    var german: String {
        switch self {
        case .heute: "Heute"
        case .ueben: "Üben"
        case .ziele: "Ziele"
        case .grammatik: "Grammatik"
        case .meins: "Meins"
        case .settings: "Einstellungen"
        }
    }

    var english: String {
        switch self {
        case .heute: "Today"
        case .ueben: "Practice"
        case .ziele: "Goals"
        case .grammatik: "Grammar"
        case .meins: "Library"
        case .settings: "Settings"
        }
    }

    /// The places in the section: Üben leads its skill rooms, Meins its kinds (only the kinds
    /// with something in them). The Mac keeps Settings in its own window (⌘,), so it asks
    /// without it.
    static func sections(kinds: [MeinsKind], includesSettings: Bool = true) -> [(section: NavSidebarSection, places: [NavTab])] {
        allCases.compactMap { section in
            let places: [NavTab]
            switch section {
            case .heute: places = [.heute]
            case .ueben: places = [.ueben] + NavRoom.skills.map { .room($0) }
            case .ziele: places = NavRoom.goals.map { .room($0) }
            case .grammatik: places = [.grammatik]
            case .meins: places = [.meins] + kinds.map { .kind($0) }
            case .settings: places = includesSettings ? [.settings] : []
            }
            return places.isEmpty ? nil : (section, places)
        }
    }
}

// MARK: - Mac Go menu

nonisolated enum NavShortcuts {
    /// Keys for `count` places in order: ⌘1…⌘9 for the first nine, ⌘0 for the place at
    /// `zeroIndex` (when given), none for the rest. Never the same key twice (the old menu gave
    /// ⌘0 to four places).
    static func keys(count: Int, zeroIndex: Int? = nil) -> [Character?] {
        var next = 1
        return (0..<max(0, count)).map { index in
            if index == zeroIndex { return "0" }
            guard next <= 9 else { return nil }
            defer { next += 1 }
            return Character("\(next)")
        }
    }
}

// MARK: - Meins: the "+" menu

/// Everything the learner can add, in room order (Wortschatz, Lesen, Hören, Schreiben, Ziele),
/// so the menu teaches the map. Each kind's own list keeps its own "+" too.
nonisolated enum MeinsAddAction: String, CaseIterable, Identifiable, Sendable {
    case deck, story, song, textLink, photoScan, journal, schreibblatt, classEntry, jobAd, phrase, importDeck

    var id: String { rawValue }

    var german: String {
        switch self {
        case .deck: "Deck erstellen"
        case .story: "Geschichte"
        case .song: "Lied hinzufügen"
        case .textLink: "Text oder Link"
        case .photoScan: "Foto scannen"
        case .journal: "Tagebucheintrag"
        case .schreibblatt: "Schreibblatt"
        case .classEntry: "Unterricht eintragen"
        case .jobAd: "Stellenanzeige"
        case .phrase: "Phrase"
        case .importDeck: "Deck importieren"
        }
    }

    var english: String {
        switch self {
        case .deck: "New deck"
        case .story: "New story"
        case .song: "Add a song"
        case .textLink: "Text or link"
        case .photoScan: "Scan a photo"
        case .journal: "Journal entry"
        case .schreibblatt: "Writing sheet"
        case .classEntry: "Log a class"
        case .jobAd: "Job ad"
        case .phrase: "Phrase"
        case .importDeck: "Import a deck"
        }
    }

    var systemImage: String {
        switch self {
        case .deck: "rectangle.stack.badge.plus"
        case .story: "book.pages"
        case .song: "music.note"
        case .textLink: "link"
        case .photoScan: "camera.viewfinder"
        case .journal: "square.and.pencil"
        case .schreibblatt: "pencil.and.list.clipboard"
        case .classEntry: "graduationcap"
        case .jobAd: "briefcase"
        case .phrase: "text.quote"
        case .importDeck: "square.and.arrow.down"
        }
    }
}

// MARK: - Meins: pins and the recent feed

/// One saved thing, by kind and id: what a pin stores ("lieder:<uuid>").
nonisolated struct MeinsItemRef: Hashable, Sendable {
    var kind: MeinsKind
    var id: String

    var key: String { "\(kind.rawValue):\(id)" }

    init(kind: MeinsKind, id: String) {
        self.kind = kind
        self.id = id
    }

    init?(key: String) {
        guard let colon = key.firstIndex(of: ":"),
              let kind = MeinsKind(rawValue: String(key[..<colon])) else { return nil }
        let id = String(key[key.index(after: colon)...])
        guard !id.isEmpty else { return nil }
        self.init(kind: kind, id: id)
    }
}

/// A row in Meins' recent feed or Heute's Zuletzt.
nonisolated struct MeinsFeedItem: Identifiable, Hashable, Sendable {
    var ref: MeinsItemRef
    var title: String
    var date: Date

    var id: String { ref.key }
}

/// Pinned items: UserDefaults `meins.pins` (newest pin first). On iOS/Mac they travel through
/// iCloud (`MeinsPinsSyncDocument`, docs/ICLOUD_SYNC.md): pins from every device are kept (a
/// union), an unpin is honoured, and the order is the newest change's. Android keeps its pins
/// on the device for now.
nonisolated enum MeinsPins {
    static let defaultsKey = "meins.pins"
    /// When each pin was made and when the list last changed (JSON `Meta`): what sync merges by.
    static let metaKey = "meins.pins.meta"
    /// More than a screenful of pins is a second list, not a shortcut.
    static let limit = 12

    static func decode(_ stored: String) -> [String] {
        stored.split(separator: "\n").map(String.init).filter { MeinsItemRef(key: $0) != nil }
    }

    static func encode(_ keys: [String]) -> String {
        keys.joined(separator: "\n")
    }

    /// Pins `key` (newest first) or takes the pin off when it is already there.
    static func toggled(_ keys: [String], _ key: String) -> [String] {
        if keys.contains(key) { return keys.filter { $0 != key } }
        return Array(([key] + keys).prefix(limit))
    }

    /// The pinned items that still exist, in pin order.
    static func pinned(_ items: [MeinsFeedItem], keys: [String]) -> [MeinsFeedItem] {
        let byKey = Dictionary(items.map { ($0.ref.key, $0) }, uniquingKeysWith: { first, _ in first })
        return keys.compactMap { byKey[$0] }
    }

    // MARK: Sync

    /// What sync needs besides the list: when each pin was made (seconds since the reference
    /// date) and when the list last changed.
    nonisolated struct Meta: Codable, Equatable, Sendable {
        var setAt: Double
        var pinnedAt: [String: Double]

        static func decode(_ data: Data?) -> Meta? {
            data.flatMap { try? JSONDecoder().decode(Meta.self, from: $0) }
        }

        var encoded: Data? { try? JSONEncoder().encode(self) }
    }

    /// The meta after a toggle at `now`: a new pin gets its date, an unpinned key loses it.
    static func meta(after keys: [String], previous: Meta?, now: Date) -> Meta {
        let t = now.timeIntervalSinceReferenceDate
        var pinnedAt: [String: Double] = [:]
        for key in keys { pinnedAt[key] = previous?.pinnedAt[key] ?? t }
        return Meta(setAt: t, pinnedAt: pinnedAt)
    }

    /// The meta for pins made before sync knew about them: the oldest possible dates, so any pin
    /// or order made since on another device wins over them.
    static func bootstrapMeta(for keys: [String]) -> Meta {
        Meta(setAt: 1, pinnedAt: Dictionary(keys.map { ($0, 1.0) }, uniquingKeysWith: { first, _ in first }))
    }

    /// The list after a merge: every pinned key (`pinnedAt`, the union the merge kept), in the
    /// order of the newest change (`order`); pins that list doesn't know (made on another device
    /// meanwhile) go first, newest first. Capped at `limit`, dropping the end.
    static func resolve(order: [String], pinnedAt: [String: Double]) -> [String] {
        let valid = Set(pinnedAt.keys.filter { MeinsItemRef(key: $0) != nil })
        let known = Set(order)
        let fresh = valid.filter { !known.contains($0) }
            .sorted { (pinnedAt[$0] ?? 0, $1) > (pinnedAt[$1] ?? 0, $0) }
        var seen = Set<String>()
        let ordered = order.filter { valid.contains($0) && seen.insert($0).inserted }
        return Array((fresh + ordered).prefix(limit))
    }
}

nonisolated enum MeinsFeed {
    /// The newest items across kinds, newest first.
    static func recent(_ items: [MeinsFeedItem], limit: Int) -> [MeinsFeedItem] {
        Array(items.sorted { $0.date > $1.date }.prefix(max(0, limit)))
    }
}
