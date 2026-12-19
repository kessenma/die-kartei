//
//  FeatureDestination.swift
//  german-ai-flashcards
//
//  Where each place in the rooms layout leads: a feature id (FeatureCatalog) to its screen, a
//  room to its room page, a Meins kind to its list, a saved item to its own screen, and a "+"
//  menu choice to the screen that adds it. One switch per kind of place, so Üben's tiles, a
//  room's Starten, search results and the iPad sidebar all open the same screens. Nothing here is
//  new: every case is an existing screen.
//

import SwiftUI
import SwiftData

struct FeatureDestination: View {
    let featureID: String
    @Environment(\.navServices) private var services

    /// The one feature that opens as a sheet rather than a push.
    static func presentsAsSheet(_ id: String) -> Bool { id == "dokument" }

    var body: some View {
        if let services {
            destination(services)
                .navRestoreStep(.feature(featureID))
        } else {
            ContentUnavailableView("Not available here", systemImage: "questionmark.square.dashed")
        }
    }

    @ViewBuilder
    private func destination(_ s: NavServices) -> some View {
        let mm = s.modelManager
        let mlx = s.mlxService
        switch featureID {
        case "karten": UnifiedLibraryView(modelManager: mm, mlxService: mlx, only: .decks)
        case "goethe": WortschatzHubView(coordinator: s.coordinator)
        case "phrasen": PhraseLibraryView(modelManager: mm, mlxService: mlx)
        case "deckErstellen": HomeView(service: s.coordinator, onGenerationComplete: s.onGenerationComplete)
        case "perfekt": PerfektVerbsDoor()
        case "batch": BatchQueueView(coordinator: s.coordinator)
        case "geschichten": StoryListView(modelManager: mm, mlxService: mlx)
        case "textLink": PaperListView(modelManager: mm, mlxService: mlx)
        case "fotoScan": PhotoScanListView(modelManager: mm, mlxService: mlx)
        case "diktat": DiktatSetupView(modelManager: mm)
        case "zahlen": ZahlenSetupView(modelManager: mm)
        case "gist": HoerenStoryPickerView(modelManager: mm, mlxService: mlx)
        case "hoerCheck": HoerenCheckView(modelManager: mm)
        case "lieder": SongListView(modelManager: mm, mlxService: mlx)
        case "gespraech": ConversationListView(modelManager: mm, mlxService: mlx)
        case "stammtisch": ConversationListView(modelManager: mm, mlxService: mlx, opensStammtisch: true)
        case "satzVerbessern": CoachNotesView(modelManager: mm)
        case "interview": JobPrepHubView(modelManager: mm, mlxService: mlx)
        case "tagebuch": SchreibenHubView(modelManager: mm, mlxService: mlx)
        case "aufsatz": SchreibenHubView(modelManager: mm, mlxService: mlx, opensEssayPicker: true)
        case "schreibblatt": SchreibblattHubView()
        case "zeichnen": ZeichnenHubView()
        case "galgen": HangmanSetupView(modelManager: mm)
        case "matching": MatchingDeckPickerView(modelManager: mm)
        case "derDieDas": ArticleGameSetupView(modelManager: mm, mlxService: mlx)
        case "deutschkurs": ClassNotesHubView(modelManager: mm, mlxService: mlx)
        case "beruf": JobPrepHubView(modelManager: mm, mlxService: mlx)
        default: ContentUnavailableView("Not found", systemImage: "questionmark.square.dashed")
        }
    }
}

/// A room's page: the two goals keep their own hubs (already Starten → Weiter → Deine … → Mehr,
/// with the homework on top in Deutschkurs); the skills use `RoomView`.
struct RoomDestination: View {
    let room: NavRoom
    @Environment(\.navServices) private var services

    var body: some View {
        Group {
        if let services {
            switch room {
            case .deutschkurs:
                ClassNotesHubView(modelManager: services.modelManager, mlxService: services.mlxService)
            case .beruf:
                JobPrepHubView(modelManager: services.modelManager, mlxService: services.mlxService)
            default:
                RoomView(room: room)
            }
        }
        }
        .navRestoreStep(.room(room))
    }
}

/// A Meins kind's list: the existing list screens, each with its own "+".
struct KindDestination: View {
    let kind: MeinsKind
    @Environment(\.navServices) private var services

    var body: some View {
        Group {
        if let s = services {
            let mm = s.modelManager
            let mlx = s.mlxService
            switch kind {
            case .decks: UnifiedLibraryView(modelManager: mm, mlxService: mlx, only: .decks)
            case .gespraeche: ConversationListView(modelManager: mm, mlxService: mlx)
            case .phrasen: PhraseLibraryView(modelManager: mm, mlxService: mlx)
            case .geschichten: StoryListView(modelManager: mm, mlxService: mlx)
            case .lieder: SongListView(modelManager: mm, mlxService: mlx)
            case .texte: TexteKindView()
            case .tagebuch: JournalTimelineView(modelManager: mm, mlxService: mlx)
            case .schreibblaetter: SchreibblattHubView()
            case .bildermappe: ZeichnenHubView()
            case .handouts: ClassMaterialListView(modelManager: mm, mlxService: mlx)
            case .stellenanzeigen: JobPostingListView(modelManager: mm, mlxService: mlx)
            }
        }
        }
        .navRestoreStep(.kind(kind))
    }
}

/// Texte & Scans: imported texts and links, and photo scans, are two lists today.
private struct TexteKindView: View {
    @Environment(\.navServices) private var services
    @Query private var papers: [StudyPaper]

    private var scans: Int { papers.filter { $0.sourceURL?.hasPrefix("photo://") == true }.count }

    var body: some View {
        List {
            if let s = services {
                Section {
                    NavigationLink {
                        PaperListView(modelManager: s.modelManager, mlxService: s.mlxService)
                    } label: {
                        LabeledContent {
                            Text("\(papers.count - scans)")
                        } label: {
                            Label { BiText("Texte & Links", "Texts and links") } icon: { Image(systemName: "doc.text.magnifyingglass") }
                        }
                    }
                    NavigationLink {
                        PhotoScanListView(modelManager: s.modelManager, mlxService: s.mlxService)
                    } label: {
                        LabeledContent {
                            Text("\(scans)")
                        } label: {
                            Label { BiText("Scans", "Photo scans") } icon: { Image(systemName: "camera.viewfinder") }
                        }
                    }
                }
                .themedListRow()
            }
        }
        .themedListScreen()
        .biNavigationTitle(MeinsKind.texte.german, MeinsKind.texte.english)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Perfekt-Verben at the learner's Wortschatz level, outside the Wortschatz box.
struct PerfektVerbsDoor: View {
    @Environment(ActivityRouter.self) private var router
    @Environment(\.modelContext) private var modelContext

    private var level: PastTenseLevel {
        switch WortschatzScope.load().orderedLevels.first ?? .a1 {
        case .a1: .a1
        case .a2: .a2
        case .b1: .b1
        }
    }

    var body: some View {
        PastTenseLevelView(level: level) { cards, topic, style, label in
            let store = DeckStore(modelContext: modelContext)
            router.launch(.cardDeck(store.pastTenseSession(cards: cards, topic: topic, style: style, label: label)))
        }
    }
}

/// A saved item from Meins' feed or pins, opened on its own screen. Decks start their player
/// instead (see `MeinsItemButton`).
struct MeinsItemDestination: View {
    let ref: MeinsItemRef
    @Environment(\.navServices) private var services
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        if let s = services {
            content(s)
        }
    }

    @ViewBuilder
    private func content(_ s: NavServices) -> some View {
        let mm = s.modelManager
        let mlx = s.mlxService
        let uuid = UUID(uuidString: ref.id)
        switch ref.kind {
        case .geschichten:
            if let story: StudyStory = fetch(uuid) { StoryDetailView(story: story, modelManager: mm, mlxService: mlx) }
        case .lieder:
            if let song: Song = fetch(uuid) { SongDetailView(song: song, modelManager: mm, mlxService: mlx) }
        case .texte:
            if let paper: StudyPaper = fetch(uuid) { PaperDetailView(paper: paper, modelManager: mm, mlxService: mlx) }
        case .tagebuch:
            if let entry: JournalEntry = fetch(uuid) { JournalEntryView(entry: entry, modelManager: mm, mlxService: mlx) }
        case .handouts:
            if let material: ClassMaterial = fetch(uuid) { ClassMaterialDetailView(material: material, modelManager: mm, mlxService: mlx) }
        case .stellenanzeigen:
            if let posting: JobPosting = fetch(uuid) { JobPostingDetailView(posting: posting, modelManager: mm, mlxService: mlx) }
        case .schreibblaetter:
            if let sheet: SchreibblattSheet = fetch(uuid) {
                SchreibblattSheetView(sheet: sheet)
            } else {
                KindDestination(kind: .schreibblaetter)
            }
        case .gespraeche:
            // A chat is a full-screen cover over its list: the list opens it (at its newest message).
            ConversationListView(modelManager: mm, mlxService: mlx, opensConversation: uuid)
        case .decks, .phrasen, .bildermappe:
            KindDestination(kind: ref.kind)
        }
    }

    private func fetch<T: PersistentModel>(_ id: UUID?) -> T? {
        guard let id else { return nil }
        return MeinsStore.object(T.self, id: id, in: modelContext)
    }
}

/// A "+" menu choice: the screen that adds it, with its add sheet already up where it has one.
struct AddDestination: View {
    let action: MeinsAddAction
    @Environment(\.navServices) private var services

    var body: some View {
        if let s = services {
            let mm = s.modelManager
            let mlx = s.mlxService
            switch action {
            case .deck: HomeView(service: s.coordinator, onGenerationComplete: s.onGenerationComplete)
            case .story: StorySetupView(modelManager: mm, mlxService: mlx)
            case .song: SongListView(modelManager: mm, mlxService: mlx, startsAdding: true)
            case .textLink: PaperListView(modelManager: mm, mlxService: mlx, startsAdding: true)
            case .photoScan: PhotoScanListView(modelManager: mm, mlxService: mlx)
            case .journal: JournalTodayWriteView(prompt: nil, modelManager: mm, mlxService: mlx)
            case .schreibblatt: SchreibblattHubView(startsAdding: true)
            case .classEntry: ClassNotesHubView(modelManager: mm, mlxService: mlx, startsLogging: true)
            case .jobAd: JobPostingListView(modelManager: mm, mlxService: mlx, startsAdding: true)
            case .phrase: PhraseLibraryView(modelManager: mm, mlxService: mlx, startsAdding: true)
            case .importDeck: EmptyView() // a file importer on Meins itself
            }
        }
    }
}
