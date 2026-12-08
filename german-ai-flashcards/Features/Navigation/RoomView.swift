//
//  RoomView.swift
//  german-ai-flashcards
//
//  A skill room in the rooms layout (docs/NAVIGATION.md ▸ Rooms). One layout for every room:
//  Starten (what you can do here, from FeatureCatalog), Weiter (pick up the newest thing),
//  Deine … (your own things in this room, "Alle ›" to the Meins list), Mehr (progress and the
//  rest). The screens behind every row already exist; this page only gives each one a door.
//

import SwiftUI
import SwiftData

struct RoomView: View {
    let room: NavRoom

    @Environment(\.navServices) private var services
    @Environment(\.modelContext) private var modelContext
    @Environment(ActivityRouter.self) private var router

    @State private var yours: [MeinsFeedItem] = []
    @State private var resume: SavedDeck?

    var body: some View {
        List {
            Section {
                BiTitle(room.german, room.english)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
            }

            Section {
                ForEach(FeatureCatalog.features(in: room)) { feature in
                    FeatureLink(feature: feature) {
                        FeatureRow(feature: feature, tint: room.tint)
                    }
                }
            } header: {
                BiSectionHeader("Starten", "Start")
            }
            .themedListRow()

            weiterSection

            if !yoursRest.isEmpty {
                Section {
                    ForEach(yoursRest) { item in
                        MeinsItemRow(item: item, isPinned: false, onTogglePin: nil)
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
        .onAppear(perform: load)
    }

    // MARK: - Weiter

    @ViewBuilder
    private var weiterSection: some View {
        if let resume {
            Section {
                Button {
                    if let session = DeckStore(modelContext: modelContext).resumeSession(for: resume) {
                        router.launch(.cardDeck(session))
                    }
                } label: {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(resume.topic)
                            Text("Paused · pick up where you stopped")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "play.circle.fill").foregroundStyle(room.tint)
                    }
                }
                .buttonStyle(.plain)
            } header: {
                BiSectionHeader("Weiter", "Continue")
            }
            .themedListRow()
        } else if let newest = yours.first, room != .wortschatz {
            Section {
                MeinsItemRow(item: newest, isPinned: false, onTogglePin: nil)
            } header: {
                BiSectionHeader("Weiter", "Continue")
            }
            .themedListRow()
        }
    }

    // MARK: - Mehr

    @ViewBuilder
    private var mehrSection: some View {
        if let s = services {
            switch room {
            case .lesen:
                Section {
                    NavigationLink {
                        StoryProgressView()
                    } label: {
                        Label { BiText("Lesefortschritt", "Reading progress") } icon: { Image(systemName: "chart.bar.xaxis") }
                    }
                } header: { BiSectionHeader("Mehr", "More") }
                .themedListRow()
            case .hoeren:
                Section {
                    NavigationLink {
                        HoerenStatsView()
                    } label: {
                        Label { BiText("Statistik", "What you hear well") } icon: { Image(systemName: "chart.bar") }
                    }
                } header: { BiSectionHeader("Mehr", "More") }
                .themedListRow()
            case .sprechen:
                Section {
                    NavigationLink {
                        CoachNotesView(modelManager: s.modelManager)
                    } label: {
                        Label { BiText("Notizen des Coachs", "Coach's notes") } icon: { Image(systemName: "note.text") }
                    }
                    NavigationLink {
                        ConversationQualityView()
                    } label: {
                        Label { BiText("Gespräche", "How your chats went") } icon: { Image(systemName: "chart.line.uptrend.xyaxis") }
                    }
                } header: { BiSectionHeader("Mehr", "More") }
                .themedListRow()
            case .schreiben:
                Section {
                    NavigationLink {
                        JournalTimelineView(modelManager: s.modelManager, mlxService: s.mlxService)
                    } label: {
                        Label { BiText("Alle Einträge", "Every entry") } icon: { Image(systemName: "calendar") }
                    }
                } header: { BiSectionHeader("Mehr", "More") }
                .themedListRow()
            case .wortschatz:
                Section {
                    NavigationLink {
                        MatchingDeckPickerView(modelManager: s.modelManager)
                    } label: {
                        Label { BiText("Karten-Paare", "Card matching") } icon: { Image(systemName: "square.grid.2x2.fill") }
                    }
                } header: { BiSectionHeader("Mehr", "More") }
                .themedListRow()
            case .spiele, .deutschkurs, .beruf:
                EmptyView()
            }
        }
    }

    // MARK: - Data

    /// "Deine …" without the item Weiter already shows.
    private var yoursRest: [MeinsFeedItem] {
        resume == nil && room != .wortschatz ? Array(yours.dropFirst()) : yours
    }

    /// The Meins kind behind "Deine …".
    private var yoursKind: MeinsKind? {
        switch room {
        case .wortschatz: .decks
        case .lesen: .geschichten
        case .hoeren: .lieder
        case .sprechen: .gespraeche
        case .schreiben: .tagebuch
        case .spiele, .deutschkurs, .beruf: nil
        }
    }

    private var yoursKinds: Set<MeinsKind> {
        switch room {
        case .wortschatz: [.decks]
        case .lesen: [.geschichten, .texte]
        case .hoeren: [.lieder]
        case .sprechen: [.gespraeche]
        case .schreiben: [.tagebuch, .schreibblaetter]
        case .spiele, .deutschkurs, .beruf: []
        }
    }

    private func load() {
        let kinds = yoursKinds
        yours = kinds.isEmpty ? [] : Array(MeinsStore.feed(in: modelContext, perKind: 4)
            .filter { kinds.contains($0.ref.kind) }.prefix(4))
        if room == .wortschatz {
            let decks = (try? modelContext.fetch(FetchDescriptor<SavedDeck>())) ?? []
            resume = decks.filter { $0.pausedAt != nil }
                .max { ($0.pausedAt ?? .distantPast) < ($1.pausedAt ?? .distantPast) }
        }
    }
}
