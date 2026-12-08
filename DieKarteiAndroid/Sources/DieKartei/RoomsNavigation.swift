@testable import DieKarteiCore
import SwiftUI

// The rooms layout's shared pieces on Android (docs/NAVIGATION.md ▸ Android notes): which catalog
// features Android has, where each feature / room / Meins kind / saved item / "+" choice leads
// (iOS FeatureDestination.swift), and the tiles and rows a feature is shown as (iOS
// NavigationSupport.swift). Every destination is an existing Android screen; a catalog entry with
// no Android screen is hidden rather than linked to a dead end.

// MARK: - The catalog on Android

@MainActor
enum AndroidCatalog {
    /// Catalog features with no Android screen yet (docs/NAVIGATION.md ▸ Android: not ported).
    static let notOnAndroid: Set<String> = [
        "deckErstellen",  // deck generation with the tutor
        "dokument",       // vocab sheets / PDFs as cards
        "batch",          // the batch queue
        "textLink",       // papers and links
        "fotoScan",       // photo scans
        "zeichnen",       // drawing
    ]

    /// Android-only screens the classic Home lists, kept reachable in their rooms.
    static let extras: [PracticeFeature] = [
        .init("satzPruefen", .sprechen, "Satz prüfen", "Check a sentence", "One sentence, checked by the tutor",
              "checkmark.bubble", synonyms: ["check a sentence", "sentence check", "correct", "korrektur", "grammar check"]),
        .init("wortsuche", .spiele, "Wortsuche", "Word search", "Find the Goethe words in a grid of letters",
              "square.grid.3x3.square", synonyms: ["word search", "puzzle", "letters", "grid", "suchen"], main: true),
    ]

    /// Every feature Android can open, in catalog order (Android's extras after their room's own).
    static let all: [PracticeFeature] = {
        var list = FeatureCatalog.all.filter { !notOnAndroid.contains($0.id) }
        for extra in extras {
            let lastInRoom = list.lastIndex { $0.room == extra.room }
            list.insert(extra, at: lastInRoom.map { $0 + 1 } ?? list.count)
        }
        return list
    }()

    static func feature(_ id: String) -> PracticeFeature? { all.first { $0.id == id } }

    /// A room's Starten list: its own features, then the ones it shares (Lieder in Lesen).
    static func features(in room: NavRoom) -> [PracticeFeature] {
        all.filter { $0.room == room } + all.filter { $0.alsoIn == room }
    }

    /// The tiles Üben shows for a room before "Alle ›".
    static func mainFeatures(in room: NavRoom) -> [PracticeFeature] {
        features(in: room).filter(\.isMain)
    }

    /// The "+" choices Android can do (no deck generation, papers or photo scans yet).
    static let addActions: [MeinsAddAction] = MeinsAddAction.allCases.filter {
        $0 != .deck && $0 != .textLink && $0 != .photoScan
    }
}

/// The colour a room's icons take (iOS NavigationSupport.swift).
extension NavRoom {
    var tint: Color {
        switch self {
        case .wortschatz: .blue
        case .lesen: .brown
        case .hoeren: HoerenTile.tint
        case .sprechen: .green
        case .schreiben: .indigo
        case .spiele: .orange
        case .deutschkurs: .purple
        case .beruf: .teal
        }
    }
}

// MARK: - Destinations

/// A feature id → its Android screen (iOS `FeatureDestination`).
struct FeatureDestination: View {
    let featureID: String

    var body: some View {
        switch featureID {
        case "karten": OwnDecksView()
        case "goethe": WortschatzHubView()
        case "phrasen": PhraseLibraryView()
        case "perfekt": PerfektView()
        case "geschichten": StoryListView()
        case "diktat": DiktatSetupView(modelManager: LearnerSettings.shared)
        case "zahlen": ZahlenSetupView(modelManager: LearnerSettings.shared)
        case "gist": HoerenStoryPickerView()
        case "hoerCheck": HoerenCheckView(modelManager: LearnerSettings.shared)
        case "lieder": SongListView()
        case "gespraech": ConversationPracticeView()
        case "stammtisch": GespraechView(opensStammtisch: true)
        case "satzVerbessern": CoachNotesView()
        case "satzPruefen": SatzPruefenView()
        case "interview": JobPrepHubView()
        case "tagebuch": SchreibenHubView()
        case "aufsatz": SchreibenHubView(opensEssayPicker: true)
        case "schreibblatt": SchreibblattHubView()
        case "galgen": HangmanSetupView(modelManager: LearnerSettings.shared)
        case "matching": MatchingDeckPickerView()
        case "derDieDas": ArticleGameSetupView()
        case "wortsuche": WortsucheView()
        case "deutschkurs": ClassNotesHubView()
        case "beruf": JobPrepHubView()
        default: ContentUnavailableView("Not found", systemImage: "questionmark.square.dashed")
        }
    }
}

/// A room's page: the two goals keep their own hubs; the skills use `RoomView`.
struct RoomDestination: View {
    let room: NavRoom

    var body: some View {
        switch room {
        case .deutschkurs: ClassNotesHubView()
        case .beruf: JobPrepHubView()
        default: RoomView(room: room)
        }
    }
}

/// A Meins kind's list: the existing Android list screens.
struct KindDestination: View {
    let kind: MeinsKind

    var body: some View {
        switch kind {
        case .decks: OwnDecksView()
        case .gespraeche: ConversationPracticeView()
        case .phrasen: PhraseLibraryView()
        case .geschichten: StoryListView()
        case .lieder: SongListView()
        case .tagebuch: JournalTimelineView()
        case .schreibblaetter: SchreibblattHubView()
        case .handouts: ClassNotesHubView()
        case .stellenanzeigen: JobPrepHubView()
        case .texte, .bildermappe:
            // Not on Android: never listed (MeinsSource counts none).
            ContentUnavailableView("Not on Android yet", systemImage: "questionmark.square.dashed")
        }
    }
}

/// A saved item from Meins' feed, pins, a room or Heute's Zuletzt, on its own screen. Decks open
/// their player instead (`MeinsItemRow`).
struct MeinsItemDestination: View {
    let ref: MeinsItemRef
    @State var stories = StoryLibrary.shared
    @State var songs = SongLibrary.shared
    @State var journal = JournalLibrary.shared
    @State var chats = ChatHistory.shared
    @State var classNotes = ClassNotesLibrary.shared
    @State var jobs = JobPrepLibrary.shared

    var body: some View {
        let id = UUID(uuidString: ref.id)
        switch ref.kind {
        case .geschichten:
            if let id { StoryDetailView(storyID: id) }
        case .lieder:
            if let id { SongDetailView(songID: id) }
        case .tagebuch:
            if let id, let entry = journal.entry(id) { JournalEntryView(entry: entry) }
        case .gespraeche:
            if let id, let chat = chats.chats.first(where: { $0.id == id }) { GespraechView(resume: chat) }
        case .handouts:
            if let id { ClassMaterialDetailView(materialID: id) }
        case .stellenanzeigen:
            if let id { JobPostingReaderView(postingID: id) }
        case .decks, .phrasen, .schreibblaetter, .texte, .bildermappe:
            KindDestination(kind: ref.kind)
        }
    }
}

/// A "+" choice: the screen that adds it, with its add sheet already up where it has one.
struct AddDestination: View {
    let action: MeinsAddAction

    var body: some View {
        switch action {
        case .story: StorySetupView()
        case .song: SongListView(startsAdding: true)
        case .journal: JournalTodayWriteView(prompt: nil)
        case .schreibblatt: SchreibblattHubView(startsAdding: true)
        case .classEntry: ClassNotesHubView(startsLogging: true)
        case .jobAd: JobPrepHubView(startsAdding: true)
        case .phrase: PhraseEditorView(phrase: nil)
        case .deck, .textLink, .photoScan, .importDeck:
            // Not offered on Android (`AndroidCatalog.addActions`); the import is a file picker.
            ContentUnavailableView("Not on Android yet", systemImage: "questionmark.square.dashed")
        }
    }
}

/// Karten / Meins ▸ Decks: the Library's own-deck list without the Library's segments.
struct OwnDecksView: View {
    var body: some View {
        LibraryDecksList()
            .biNavigationTitle("Decks", "Decks")
            .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - NEU

/// Runs `action` once, shortly after the view first appears with `when` true: a door from
/// elsewhere (Meins ▸ +, an Üben tile) that opens this screen's own add sheet (iOS `startsOnce`).
/// The delay lets the push finish; a sheet raised mid-push is dropped.
extension View {
    func startsOnce(_ when: Bool, perform action: @escaping () -> Void) -> some View {
        modifier(StartsOnce(when: when, action: action))
    }
}

struct StartsOnce: ViewModifier {
    let when: Bool
    let action: () -> Void
    @State var done = false

    func body(content: Content) -> some View {
        content.task {
            guard when, !done else { return }
            done = true
            try? await Task.sleep(nanoseconds: 450_000_000)
            action()
        }
    }
}

/// The small "NEU" capsule.
struct NewTagBadge: View {
    var body: some View {
        Text(verbatim: "NEU")
            .font(.caption2.weight(.heavy))
            .foregroundStyle(Color.white)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(Capsule().fill(Color.accentColor))
            .accessibilityLabel(Text("New"))
    }
}

// MARK: - Feature tiles and rows

/// A feature as Üben's tile: icon, name, one line. Shows NEU until opened once.
struct FeatureTile: View {
    let feature: PracticeFeature
    var tint: Color = .accentColor
    @AppStorage(NewTags.defaultsKey) var seenRaw = ""
    @AppStorage(LabelLanguage.defaultsKey) var mode: LabelLanguage = LabelLanguage.fallback

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                Image(systemName: feature.systemImage)
                    .accessibilityHidden(true)
                    .font(.title3)
                    .foregroundStyle(tint)
                    .frame(height: 24)
                Spacer(minLength: 4)
                if NewTags.isNew(feature, seen: NewTags.decode(seenRaw)) {
                    NewTagBadge()
                }
            }
            // Tiles have room for one name: German, or English in English mode.
            Text(verbatim: BilingualLabel.single(de: feature.german, en: feature.english, mode: mode))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Text(verbatim: feature.subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
        .padding(12)
        .themedCard()
    }
}

/// A feature as a list row (a room's Starten, search results).
struct FeatureRow: View {
    let feature: PracticeFeature
    var tint: Color = .accentColor
    @AppStorage(NewTags.defaultsKey) var seenRaw = ""

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: feature.systemImage)
                .accessibilityHidden(true)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    BiText(feature.german, feature.english)
                        .foregroundStyle(Color.primary)
                    if NewTags.isNew(feature, seen: NewTags.decode(seenRaw)) {
                        NewTagBadge()
                    }
                }
                Text(verbatim: feature.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }
}

/// Opens a feature (a push), and marks its NEU tag seen.
struct FeatureLink: View {
    let feature: PracticeFeature
    let label: AnyView
    @AppStorage(NewTags.defaultsKey) var seenRaw = ""

    init<LinkLabel: View>(feature: PracticeFeature, @ViewBuilder label: () -> LinkLabel) {
        self.feature = feature
        self.label = AnyView(label())
    }

    var body: some View {
        NavigationLink {
            FeatureDestination(featureID: feature.id)
                .onAppear { markSeen() }
        } label: {
            label
        }
    }

    func markSeen() {
        let updated = NewTags.markingSeen(feature.id, in: seenRaw)
        if updated != seenRaw { seenRaw = updated }
    }
}
