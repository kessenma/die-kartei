#if os(macOS)
import SwiftUI

/// How the Mac window navigates: a sidebar (the default), or the iPhone's bottom tab bar.
enum MacNavigationStyle: String {
    case sidebar, tabBar

    static let defaultsKey = "mac.navigationStyle"
}

/// One place the Mac sidebar goes. Home's seven activity categories and its two goal cards sit in the
/// sidebar directly, so everything is one click away and Home itself is just For You.
enum MacDestination: String, CaseIterable, Identifiable, Hashable {
    case home
    case vocabulary, grammar, reading, speaking, listening, spiele, batch
    /// The Schreiben room: a Home wide tile on iOS, a practice item here.
    case schreiben
    /// The Hören room: a Home wide tile on iOS, a practice item here.
    case hoeren
    /// Schreibblatt and Zeichnen: Home wide tiles on iOS, missing here until the nav redesign.
    case schreibblatt, zeichnen
    case deutschkurs, jobPrep
    case library

    enum Section: CaseIterable {
        case start, practice, goals, collection

        var title: String? {
            switch self {
            case .start, .collection: nil
            case .practice: String.bi("Üben · Practice")
            case .goals: String.bi("Ziele · Goals")
            }
        }

        var destinations: [MacDestination] { MacDestination.allCases.filter { $0.section == self } }
    }

    var id: String { rawValue }

    var section: Section {
        switch self {
        case .home: .start
        case .vocabulary, .grammar, .reading, .speaking, .listening, .spiele, .batch, .schreiben, .hoeren,
             .schreibblatt, .zeichnen: .practice
        case .deutschkurs, .jobPrep: .goals
        case .library: .collection
        }
    }

    /// The Home category this destination shows, for the seven practice items.
    var category: ActivityCategory? {
        switch self {
        case .vocabulary: .vocabulary
        case .grammar: .grammar
        case .reading: .reading
        case .speaking: .speaking
        case .listening: .listening
        case .spiele: .spiele
        case .batch: .batch
        case .home, .schreiben, .hoeren, .schreibblatt, .zeichnen, .deutschkurs, .jobPrep, .library: nil
        }
    }

    var title: String {
        switch self {
        case .home: "Home"
        case .schreiben: SchreibenTile.title
        case .hoeren: HoerenTile.title
        case .schreibblatt: "Schreibblatt"
        case .zeichnen: "Zeichnen"
        case .deutschkurs: "Deutschkurs"
        case .jobPrep: "Job Prep"
        case .library: "Library"
        default: category?.title ?? rawValue
        }
    }

    var systemImage: String {
        switch self {
        case .home: "house"
        case .schreiben: SchreibenTile.systemImage
        case .hoeren: HoerenTile.systemImage
        case .schreibblatt: "pencil.and.list.clipboard"
        case .zeichnen: "paintbrush.pointed"
        case .deutschkurs: "graduationcap"
        case .jobPrep: "briefcase"
        case .library: "brain.head.profile"
        default: category?.systemImage ?? "circle"
        }
    }

    /// ⌘1 … ⌘9 in sidebar order, ⌘0 for Library (as the docs say), none for the rest: one key
    /// per place (`NavShortcuts`; it used to give ⌘0 to four places).
    var shortcut: KeyEquivalent? {
        let all = MacDestination.allCases
        let keys = NavShortcuts.keys(count: all.count, zeroIndex: all.firstIndex(of: .library))
        guard let index = all.firstIndex(of: self), let key = keys[index] else { return nil }
        return KeyEquivalent(key)
    }
}

/// The rooms layout's sidebar on the Mac (Settings ▸ Appearance ▸ Navigation ▸ Neu): the same
/// tree as the iPad's, Settings stays its own window.
enum MacRoomsSidebar {
    enum Section: CaseIterable {
        case start, rooms, goals, library

        var title: (de: String, en: String)? {
            switch self {
            case .start: nil
            case .rooms: ("Üben", "Practice")
            case .goals: ("Ziele", "Goals")
            case .library: ("Meins", "Library")
            }
        }
    }

    /// The places of a section; the library's kinds are the ones with something in them.
    static func places(_ section: Section, kinds: [MeinsKind]) -> [NavTab] {
        switch section {
        case .start: [.heute, .ueben, .grammatik]
        case .rooms: NavRoom.skills.map { .room($0) }
        case .goals: NavRoom.goals.map { .room($0) }
        case .library: [.meins] + kinds.map { .kind($0) }
        }
    }

    /// The Go menu's keys: the four tabs first (⌘1–⌘4), then the skill rooms (⌘5–⌘9).
    static func shortcut(for tab: NavTab) -> KeyEquivalent? {
        let order: [NavTab] = [.heute, .ueben, .grammatik, .meins] + NavRoom.skills.map { .room($0) }
        let keys = NavShortcuts.keys(count: order.count)
        guard let index = order.firstIndex(of: tab), let key = keys[index] else { return nil }
        return KeyEquivalent(key)
    }
}

/// The Mac window's navigation state, owned by the App so the menu bar can drive it too.
@MainActor @Observable
final class MacNavigator {
    var selection: MacDestination = .home
    /// The rooms layout's place.
    var roomsSelection: NavTab = .heute
    private(set) var roomsResetTokens: [NavTab: Int] = [:]

    func go(to tab: NavTab) {
        if roomsSelection == tab {
            roomsResetTokens[tab, default: 0] += 1
        } else {
            roomsSelection = tab
        }
    }

    func resetToken(for tab: NavTab) -> Int { roomsResetTokens[tab, default: 0] }
    /// Bumped when the current destination is chosen again: its stack pops back to its root.
    private(set) var resetTokens: [MacDestination: Int] = [:]
    /// File ▸ Import Deck… (⌘O).
    var showsDeckImporter = false

    func go(to destination: MacDestination) {
        if selection == destination {
            resetTokens[destination, default: 0] += 1
        } else {
            selection = destination
        }
    }

    func resetToken(for destination: MacDestination) -> Int { resetTokens[destination, default: 0] }
}
#endif
