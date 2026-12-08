@testable import DieKarteiCore
import GermanVoice
import SwiftUI

// Meins · Library on Android (docs/NAVIGATION.md; iOS MeinsView.swift + MeinsStore.swift):
// everything the learner made or saved. Pinned items (long-press to pin; kept on this phone), the
// kinds with their counts (empty kinds hide), the newest items across kinds, and one "+" for what
// Android can add. Counts and the feed come from Android's stores on `RecordStore`.

/// The Android side of iOS's `MeinsStore`: how many of each kind, and the newest items as feed
/// rows. The stores are handed in by the view that holds them as `@State` (so Compose hears of
/// their changes). Texte & Scans and Bildermappe have no Android store yet: never counted.
@MainActor
enum MeinsSource {
    @MainActor
    struct Stores {
        var decks: DeckLibrary
        var chats: ChatHistory
        var phrases: PhraseBook
        var stories: StoryLibrary
        var songs: SongLibrary
        var journal: JournalLibrary
        var sheets: SchreibblattShelf
        var classNotes: ClassNotesLibrary
        var jobs: JobPrepLibrary

        func reload() {
            decks.reload()
            chats.reload()
            phrases.reload()
            stories.reload()
            songs.reload()
            journal.reload()
            sheets.reload()
            classNotes.reload()
            jobs.reload()
        }
    }

    static func counts(_ s: Stores) -> [MeinsKind: Int] {
        [
            .decks: s.decks.decks.count,
            .gespraeche: s.chats.chats.count,
            .phrasen: s.phrases.phrases.count,
            .geschichten: s.stories.stories.count,
            .lieder: s.songs.songs.count,
            .tagebuch: s.journal.entries.count,
            .schreibblaetter: s.sheets.sheets.count,
            .handouts: s.classNotes.materials.count,
            .stellenanzeigen: s.jobs.postings.count,
        ]
    }

    /// The newest `perKind` items of every kind a learner opens again (phrases are too small to be
    /// a feed item, as on iOS), newest first overall.
    static func feed(_ s: Stores, perKind: Int = 6) -> [MeinsFeedItem] {
        func newest<T>(_ xs: [T], _ date: (T) -> Date) -> [T] {
            Array(xs.sorted { date($0) > date($1) }.prefix(perKind))
        }
        var items: [MeinsFeedItem] = []
        items += newest(s.decks.decks) { deckDate($0, s) }
            .map { item(.decks, $0.id, $0.topic, deckDate($0, s)) }
        items += newest(s.chats.chats) { $0.updatedAt }
            .map { item(.gespraeche, $0.id, $0.title, $0.updatedAt) }
        items += newest(s.stories.stories) { $0.createdAt }
            .map { item(.geschichten, $0.id, $0.title, $0.createdAt) }
        items += newest(s.songs.songs) { $0.updatedAt }
            .map { item(.lieder, $0.id, $0.title, $0.updatedAt) }
        items += newest(s.journal.entries) { $0.updatedAt }
            .map { item(.tagebuch, $0.id, journalTitle($0), $0.updatedAt) }
        items += newest(s.sheets.sheets) { $0.record.updatedAt }
            .map { item(.schreibblaetter, $0.id, $0.record.title.isEmpty ? "Schreibblatt" : $0.record.title, $0.record.updatedAt) }
        items += newest(s.classNotes.materials) { $0.createdAt }
            .map { item(.handouts, $0.id, $0.title.isEmpty ? "Handout" : $0.title, $0.createdAt) }
        items += newest(s.jobs.postings) { $0.updatedAt }
            .map { item(.stellenanzeigen, $0.id, $0.title, $0.updatedAt) }
        return items.sorted { $0.date > $1.date }
    }

    /// A deck's last use: its newest session, else when it was made.
    static func deckDate(_ deck: DeckRecord, _ s: Stores) -> Date {
        max(s.decks.results(of: deck).first?.date ?? deck.createdAt, deck.createdAt)
    }

    static func item(_ kind: MeinsKind, _ id: UUID, _ title: String, _ date: Date) -> MeinsFeedItem {
        MeinsFeedItem(ref: MeinsItemRef(kind: kind, id: id.uuidString),
                      title: title.isEmpty ? kind.german : title, date: date)
    }

    static func journalTitle(_ entry: JournalEntryRecord) -> String {
        if !entry.title.isEmpty { return entry.title }
        let firstLine = entry.text.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        if !firstLine.isEmpty { return String(firstLine.prefix(40)) }
        return entry.dayKey
    }

    /// The Meins kinds whose things a room lists under "Deine …".
    static func roomKinds(_ room: NavRoom) -> Set<MeinsKind> {
        switch room {
        case .wortschatz: [.decks]
        case .lesen: [.geschichten]
        case .hoeren: [.lieder]
        case .sprechen: [.gespraeche]
        case .schreiben: [.tagebuch, .schreibblaetter]
        case .spiele, .deutschkurs, .beruf: []
        }
    }
}

// MARK: - Meins

struct MeinsView: View {
    @AppStorage(MeinsPins.defaultsKey) var pinsRaw = ""
    @AppStorage(LabelLanguage.defaultsKey) var mode: LabelLanguage = LabelLanguage.fallback
    @State var decks = DeckLibrary.shared
    @State var chats = ChatHistory.shared
    @State var phrases = PhraseBook.shared
    @State var stories = StoryLibrary.shared
    @State var songs = SongLibrary.shared
    @State var journal = JournalLibrary.shared
    @State var sheets = SchreibblattShelf.shared
    @State var classNotes = ClassNotesLibrary.shared
    @State var jobs = JobPrepLibrary.shared
    @State var adding: MeinsAddAction?
    @State var studying: DeckRecord?

    var stores: MeinsSource.Stores {
        MeinsSource.Stores(decks: decks, chats: chats, phrases: phrases, stories: stories, songs: songs,
                           journal: journal, sheets: sheets, classNotes: classNotes, jobs: jobs)
    }

    var pins: [String] { MeinsPins.decode(pinsRaw) }

    var body: some View {
        let s = stores
        let feed = MeinsSource.feed(s)
        let pinned = MeinsPins.pinned(feed, keys: pins)
        let visible = MeinsKind.visible(counts: MeinsSource.counts(s))
        let recent = MeinsFeed.recent(feed, limit: 12).filter { !pins.contains($0.ref.key) }
        List {
            Section {
                BiTitle("Meins", "Library")
                    .listRowBackground(Color.clear)
            }

            if !pinned.isEmpty {
                Section {
                    ForEach(MeinsRowKey.keyed(pinned, "pin"), id: \.key) { row in
                        MeinsItemRow(item: row.item, isPinned: true, onTogglePin: togglePin, onOpenDeck: openDeck)
                    }
                } header: {
                    BiSectionHeader("Angeheftet", "Pinned")
                }
                .themedListRow()
            }

            Section {
                if visible.isEmpty {
                    ContentUnavailableView(
                        BilingualLabel.text(de: "Noch nichts", en: "Nothing yet", mode: mode),
                        systemImage: "tray",
                        description: Text("Decks, chats, stories, songs and everything else you make land here. Tap + to add something.")
                    )
                }
                ForEach(visible.map(\.kind), id: \.rawValue) { kind in
                    NavigationLink {
                        KindDestination(kind: kind)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: kind.systemImage)
                                .accessibilityHidden(true)
                                .foregroundStyle(.tint)
                                .frame(width: 28)
                            BiText(kind.german, kind.english)
                                .foregroundStyle(Color.primary)
                                .lineLimit(2)
                            Spacer(minLength: 8)
                            Text(verbatim: "\(visible.first { $0.kind == kind }?.count ?? 0)")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                BiSectionHeader("Alle Arten", "Every kind")
            }
            .themedListRow()

            if !recent.isEmpty {
                Section {
                    ForEach(MeinsRowKey.keyed(recent, "recent"), id: \.key) { row in
                        MeinsItemRow(item: row.item, isPinned: false, onTogglePin: togglePin, onOpenDeck: openDeck)
                    }
                } header: {
                    BiSectionHeader("Zuletzt", "Recent")
                } footer: {
                    Text("Touch and hold an item to pin it to the top. Pins stay on this phone.")
                        .font(.caption2)
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        .navigationTitle(BilingualLabel.single(de: "Meins", en: "Library", mode: mode))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { plusMenu }
        }
        .navigationDestination(isPresented: Binding(get: { adding != nil }, set: { if !$0 { adding = nil } })) {
            if let adding { AddDestination(action: adding) }
        }
        .fullScreenCover(item: $studying) { deck in
            NavigationStack { DeckSessionView(deck: deck) }
        }
        .onAppear { stores.reload() }
    }

    var plusMenu: some View {
        Menu {
            ForEach(AndroidCatalog.addActions) { action in
                Button {
                    choose(action)
                } label: {
                    Label(BilingualLabel.text(de: action.german, en: action.english, mode: mode),
                          decorativeSystemImage: action.systemImage)
                }
            }
        } label: {
            Image(systemName: "plus").spokenAs(BilingualLabel.text(de: "Hinzufügen", en: "Add", mode: mode))
        }
    }

    func choose(_ action: MeinsAddAction) {
        if action == .importDeck {
            if !DeckFiles.shared.pick() { decks.problem = "Files can't be opened here." }
        } else {
            adding = action
        }
    }

    func togglePin(_ item: MeinsFeedItem) {
        pinsRaw = MeinsPins.encode(MeinsPins.toggled(pins, item.ref.key))
    }

    func openDeck(_ item: MeinsFeedItem) {
        guard let id = UUID(uuidString: item.ref.id) else { return }
        studying = decks.decks.first { $0.id == id }
    }
}

/// Feed rows keyed per section: SkipUI keys every ForEach row across a whole List, so the same
/// item in Angeheftet and Zuletzt (or twice in one list) needs distinct keys.
struct MeinsRowKey {
    let key: String
    let item: MeinsFeedItem

    static func keyed(_ items: [MeinsFeedItem], _ section: String) -> [MeinsRowKey] {
        items.map { MeinsRowKey(key: "\(section)-\($0.ref.key)", item: $0) }
    }
}

/// One saved item: its kind's icon, title, kind and date. Decks open their player; the rest their
/// own screen. Long-press pins it (when the list offers pins).
struct MeinsItemRow: View {
    let item: MeinsFeedItem
    var isPinned: Bool = false
    var onTogglePin: ((MeinsFeedItem) -> Void)? = nil
    var onOpenDeck: ((MeinsFeedItem) -> Void)? = nil
    @AppStorage(LabelLanguage.defaultsKey) var mode: LabelLanguage = LabelLanguage.fallback

    var body: some View {
        Group {
            if item.ref.kind == .decks, let onOpenDeck {
                Button { onOpenDeck(item) } label: { label }
                    .buttonStyle(.plain)
            } else {
                NavigationLink {
                    MeinsItemDestination(ref: item.ref)
                } label: {
                    label
                }
            }
        }
        .contextMenu {
            if let onTogglePin {
                Button {
                    onTogglePin(item)
                } label: {
                    if isPinned {
                        Label(BilingualLabel.text(de: "Lösen", en: "Unpin", mode: mode), decorativeSystemImage: "pin.slash")
                    } else {
                        Label(BilingualLabel.text(de: "Anheften", en: "Pin", mode: mode), decorativeSystemImage: "pin")
                    }
                }
            }
        }
    }

    var label: some View {
        HStack(spacing: 12) {
            Image(systemName: item.ref.kind.systemImage)
                .accessibilityHidden(true)
                .foregroundStyle(.tint)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: item.title)
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                // One word: the kind is a tag here, and the date needs the room.
                Text(verbatim: "\(BilingualLabel.single(de: item.ref.kind.german, en: item.ref.kind.english, mode: mode)) · \(MeinsDates.relative(item.date))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if isPinned {
                Image(systemName: "pin.fill")
                    .accessibilityHidden(true)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
    }
}

/// "today", "yesterday", "3 days ago", or the date: iOS's `.relative(presentation: .named)`, which
/// SkipUI's Text has no format for.
enum MeinsDates {
    static func relative(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date),
                                           to: calendar.startOfDay(for: now)).day ?? 0
        switch days {
        case ..<1: return "today"
        case 1: return "yesterday"
        case 2..<7: return "\(days) days ago"
        case 7..<14: return "last week"
        case 14..<60: return "\(days / 7) weeks ago"
        default:
            let f = DateFormatter()
            f.dateStyle = .medium
            f.timeStyle = .none
            return f.string(from: date)
        }
    }
}
