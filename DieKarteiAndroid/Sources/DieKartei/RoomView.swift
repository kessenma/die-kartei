@testable import DieKarteiCore
import SwiftUI

/// A skill room in the rooms layout (docs/NAVIGATION.md ▸ Rooms; iOS RoomView.swift). One layout
/// for every room: Starten (what you can do here, the catalog features Android has), Weiter (pick
/// up the newest thing), Deine … (your own things in this room, "Alle anzeigen" to the Meins list),
/// Mehr (progress and the rest). Every row opens an existing Android screen.
struct RoomView: View {
    let room: NavRoom

    @State var decks = DeckLibrary.shared
    @State var chats = ChatHistory.shared
    @State var phrases = PhraseBook.shared
    @State var stories = StoryLibrary.shared
    @State var songs = SongLibrary.shared
    @State var journal = JournalLibrary.shared
    @State var sheets = SchreibblattShelf.shared
    @State var classNotes = ClassNotesLibrary.shared
    @State var jobs = JobPrepLibrary.shared
    @State var studying: DeckRecord?

    var stores: MeinsSource.Stores {
        MeinsSource.Stores(decks: decks, chats: chats, phrases: phrases, stories: stories, songs: songs,
                           journal: journal, sheets: sheets, classNotes: classNotes, jobs: jobs)
    }

    /// The room's own things, newest first (up to four).
    var yours: [MeinsFeedItem] {
        let kinds = MeinsSource.roomKinds(room)
        guard !kinds.isEmpty else { return [] }
        return Array(MeinsSource.feed(stores, perKind: 4).filter { kinds.contains($0.ref.kind) }.prefix(4))
    }

    /// The Meins kind behind "Deine …" and its "Alle anzeigen".
    var yoursKind: MeinsKind? {
        switch room {
        case .wortschatz: .decks
        case .lesen: .geschichten
        case .hoeren: .lieder
        case .sprechen: .gespraeche
        case .schreiben: .tagebuch
        case .spiele, .deutschkurs, .beruf: nil
        }
    }

    var body: some View {
        let own = yours
        // Weiter shows the newest; Deine … the rest. Wortschatz has no Weiter row (iOS resumes a
        // paused deck there; Android's decks don't pause yet).
        let weiter = room == .wortschatz ? nil : own.first
        let rest = weiter == nil ? own : Array(own.dropFirst())
        List {
            Section {
                BiTitle(room.german, room.english)
                    .listRowBackground(Color.clear)
            }

            Section {
                ForEach(AndroidCatalog.features(in: room)) { feature in
                    FeatureLink(feature: feature) {
                        FeatureRow(feature: feature, tint: room.tint)
                    }
                }
            } header: {
                BiSectionHeader("Starten", "Start")
            }
            .themedListRow()

            if let weiter {
                Section {
                    MeinsItemRow(item: weiter, onOpenDeck: openDeck)
                } header: {
                    BiSectionHeader("Weiter", "Continue")
                }
                .themedListRow()
            }

            if !rest.isEmpty {
                Section {
                    ForEach(MeinsRowKey.keyed(rest, "yours"), id: \.key) { row in
                        MeinsItemRow(item: row.item, onOpenDeck: openDeck)
                    }
                    if let kind = yoursKind {
                        NavigationLink {
                            KindDestination(kind: kind)
                        } label: {
                            BiText("Alle anzeigen", "Show all").foregroundStyle(.tint)
                        }
                    }
                } header: {
                    BiSectionHeader(room.yoursGerman, room.yoursEnglish)
                }
                .themedListRow()
            }

            mehrSection
        }
        .themedListScreen()
        .navigationTitle(room.german)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $studying) { deck in
            NavigationStack { DeckSessionView(deck: deck) }
        }
        .onAppear { stores.reload() }
    }

    func openDeck(_ item: MeinsFeedItem) {
        guard let id = UUID(uuidString: item.ref.id) else { return }
        studying = decks.decks.first { $0.id == id }
    }

    // MARK: - Mehr

    @ViewBuilder
    var mehrSection: some View {
        switch room {
        case .lesen:
            Section {
                mehrLink("Lesefortschritt", "Reading progress", "chart.bar.xaxis") { StoryProgressView() }
            } header: { BiSectionHeader("Mehr", "More") }
            .themedListRow()
        case .hoeren:
            Section {
                mehrLink("Statistik", "What you hear well", "chart.bar") { HoerenStatsView() }
            } header: { BiSectionHeader("Mehr", "More") }
            .themedListRow()
        case .sprechen:
            Section {
                mehrLink("Notizen des Coachs", "Coach's notes", "list.bullet.clipboard") { CoachNotesView() }
                mehrLink("Gespräche", "How your chats went", "chart.line.uptrend.xyaxis") { ConversationQualityView() }
            } header: { BiSectionHeader("Mehr", "More") }
            .themedListRow()
        case .schreiben:
            Section {
                mehrLink("Alle Einträge", "Every entry", "calendar") { JournalTimelineView() }
            } header: { BiSectionHeader("Mehr", "More") }
            .themedListRow()
        case .wortschatz:
            Section {
                mehrLink("Karten-Paare", "Card matching", "square.grid.2x2.fill") { MatchingDeckPickerView() }
            } header: { BiSectionHeader("Mehr", "More") }
            .themedListRow()
        case .spiele, .deutschkurs, .beruf:
            EmptyView()
        }
    }

    func mehrLink<Destination: View>(_ de: String, _ en: String, _ symbol: String,
                                     @ViewBuilder destination: () -> Destination) -> some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .accessibilityHidden(true)
                    .foregroundStyle(.tint)
                    .frame(width: 30)
                BiText(de, en).foregroundStyle(Color.primary)
            }
        }
    }
}
